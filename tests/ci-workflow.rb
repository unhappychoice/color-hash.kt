require 'fileutils'
require 'open3'
require 'tmpdir'
require 'yaml'

workflow = YAML.safe_load_file(File.expand_path('../.github/workflows/ci.yml', __dir__))
abort 'Expected CI on pull requests, master pushes, and release tags' unless workflow.fetch('on') == {
  'push' => { 'branches' => ['master'], 'tags' => ['[0-9]+.[0-9]+.[0-9]+'] },
  'pull_request' => { 'branches' => ['master'] }
}

jobs = workflow.fetch('jobs')
abort 'Expected only the test and Codecov jobs' unless jobs.keys.sort == %w[codecov test]
abort 'Expected permissions to be declared per job' if workflow.key?('permissions')

job = jobs.fetch('test')
abort 'Expected the test job to run on Ubuntu for every CI event' unless
  job['runs-on'] == 'ubuntu-latest' && (job.keys & %w[if needs]).empty?
abort 'Expected read-only contents access in the test job' unless job['permissions'] == { 'contents' => 'read' }

steps = job.fetch('steps')
kotlin_setup = steps.find { |step| step['name'] == 'Set up Kotlin compiler' }.fetch('run')
download, checksum, extract = kotlin_setup.gsub(/\\\n\s*/, ' ').lines
retry_options = ['--retry 3', '--max-time 60', '--retry-max-time 180']
abort 'Expected Kotlin downloads to retry with a 60-second transfer limit and a 180-second retry window' unless
  download&.start_with?('curl ') && retry_options.all? { |option| download.include?(" #{option} ") }
abort 'Expected the Kotlin ZIP checksum to be verified before extraction' unless
  checksum&.include?('| sha256sum --check') && extract&.start_with?('unzip ')

check_step = steps.find { |step| step['run'] == './scripts/check.sh' }
abort 'Expected release version checks to use the pushed tag' unless
  check_step&.dig('env', 'EXPECTED_RELEASE_VERSION') == "${{ github.ref_type == 'tag' && github.ref_name || '' }}"

notes_step = steps.fetch(steps.index(check_step) + 1)
notes_command = 'ruby scripts/release-notes.rb "$GITHUB_REF_NAME" >> "$GITHUB_STEP_SUMMARY"'
abort 'Expected release notes to run after project checks on tags' unless
  notes_step['if'] == "github.ref_type == 'tag'" && notes_step['run'] == notes_command

push_to_master = "github.event_name == 'push' && github.ref == 'refs/heads/master'"
report = 'lib/build/reports/jacoco/jacoco/jacoco.xml'
artifact = { 'name' => File.basename(report) }
store_report = steps.last
abort 'Expected the test job to store the unarchived JaCoCo XML by filename on pushes to master' unless
  store_report['uses']&.start_with?('actions/upload-artifact@') &&
  store_report['if'] == push_to_master &&
  store_report['with'] == artifact.merge(
    'path' => report,
    'archive' => false,
    'if-no-files-found' => 'error',
    'overwrite' => true
  )
abort 'Expected the test job to contain no Codecov action' if
  steps.any? { |step| step['uses']&.start_with?('codecov/codecov-action@') }

codecov = jobs.fetch('codecov')
abort 'Expected Codecov to run after successful tests on pushes to master with OIDC access' unless
  codecov['needs'] == 'test' && codecov['if'] == push_to_master &&
  codecov['permissions'] == { 'id-token' => 'write' }

upload_steps = codecov.fetch('steps')
actions = upload_steps.map { |step| step['uses']&.split('@', 2)&.first }
abort 'Expected the Codecov job to only download and upload the JaCoCo report' unless
  actions == %w[actions/download-artifact codecov/codecov-action] &&
  upload_steps.none? { |step| step.key?('run') || step.key?('if') }

download_report, upload_report = upload_steps
abort 'Expected Codecov to use the same workflow artifact and upload only its XML file with OIDC' unless
  download_report['with'] == artifact &&
  upload_report['with'] == {
    'use_oidc' => true,
    'slug' => '${{ github.repository }}',
    'override_commit' => '${{ github.sha }}',
    'files' => File.basename(report),
    'disable_search' => true,
    'fail_ci_if_error' => true
  }

sdk_setup_command = 'sh scripts/setup-android-sdk.sh'
expected = [
  %r{\Aactions/checkout@},
  %r{\Aactions/setup-java@},
  %r{\Agradle/actions/setup-gradle@},
  /\A#{Regexp.escape(sdk_setup_command)}\z/,
  %r{\A\./scripts/check\.sh\z}
]
commands = steps.map { |step| step['uses'] || step.fetch('run') }
tracked_commands = commands.select { |command| expected.any? { |pattern| pattern.match?(command) } }

abort 'Expected checkout, JDK, Gradle and Android SDK setup, and ./scripts/check.sh once and in order' unless
  tracked_commands.size == expected.size &&
  expected.zip(tracked_commands).all? { |pattern, command| pattern.match?(command) }

sdk_setup = steps.find { |step| step['run'] == sdk_setup_command }
abort 'Expected Android SDK setup to run unconditionally' if sdk_setup.key?('if')

root = File.expand_path('..', __dir__)
Dir.mktmpdir('.action-pins-test.', root) do |dir|
  checker = 'tests/ci-action-pins.sh'
  FileUtils.mkdir_p(File.join(dir, 'tests'))
  FileUtils.cp(File.join(root, checker), File.join(dir, checker))
  FileUtils.mkdir_p(File.join(dir, '.github/workflows'))
  sha = 'a' * 40
  File.write(File.join(dir, '.github/workflows/ci.yml'), "- uses: actions/checkout@#{sha} # v7.0.1\n")

  { 'pages.yml' => 'v5 # v5.0.1', 'pages.yaml' => sha }.each do |name, ref|
    path = ".github/workflows/#{name}"
    File.write(File.join(dir, path), "steps:\n  - uses: actions/deploy-pages@#{ref}\n")
    output, status = Open3.capture2('sh', checker, chdir: dir)
    abort "Expected a pin error at #{path}:2" unless !status.success? && output.start_with?("#{path}:2:")
    File.delete(File.join(dir, path))
  end

  path = '.github/workflows/ci.yml'
  mixed_steps = <<~YAML
    steps:
      - uses: actions/checkout@#{sha} # v7.0.1
      - { uses: actions/setup-java@v6 }
  YAML
  File.write(File.join(dir, path), mixed_steps)
  output, status = Open3.capture2('sh', checker, chdir: dir)
  abort "Expected a pin error at #{path}:3" unless !status.success? && output.start_with?("#{path}:3:")

  File.write(File.join(dir, path), mixed_steps.sub('@v6 }', "@#{sha} } # v6.3.0"))
  output, status = Open3.capture2('sh', checker, chdir: dir)
  abort "Expected pinned mixed steps to pass: #{output}" unless status.success?
end

notes_script = 'scripts/release-notes.rb'
notes, status = Open3.capture2('ruby', notes_script, '0.2.0', chdir: root)
abort 'Expected notes for only the requested version' unless
  status.success? && notes.start_with?("## Release 0.2.0\n\n- Configured Maven publishing") &&
  !notes.include?('## [') && !notes.include?('Hue interpolation now divides')
notes, error, status = Open3.capture3('ruby', notes_script, '999.999.999', chdir: root)
abort 'Expected a missing version to fail without writing notes' unless
  !status.success? && notes.empty? && error.include?('999.999.999')

sdk_requirements = File.readlines(File.join(root, 'gradle/android-sdk.properties'), chomp: true)
                       .reject { |line| line.empty? || line.start_with?('#') }
                       .to_h { |line| line.split('=', 2) }
platform = "android-#{sdk_requirements.fetch('android_compile_sdk')}"
build_tools = sdk_requirements.fetch('android_build_tools')

Dir.mktmpdir('.android-sdk-test.', root) do |sdk|
  sdkmanager = File.join(sdk, 'cmdline-tools/latest/bin/sdkmanager')
  FileUtils.mkdir_p(File.dirname(sdkmanager))
  File.write(sdkmanager, "#!/bin/sh\nprintf '%s\\n' \"$@\"\n")
  File.chmod(0o755, sdkmanager)
  env = { 'ANDROID_HOME' => sdk }

  output, status = Open3.capture2(env, sdk_setup_command, chdir: root)
  abort 'Expected SDK setup to install the declared platform and Build-Tools' unless
    status.success? && output.lines(chomp: true) == ["platforms;#{platform}", "build-tools;#{build_tools}"]

  android_jar = File.join(sdk, 'platforms', platform, 'android.jar')
  aapt2 = File.join(sdk, 'build-tools', build_tools, 'aapt2')
  [android_jar, aapt2].each do |file|
    FileUtils.mkdir_p(File.dirname(file))
    FileUtils.touch(file)
  end
  File.chmod(0o755, aapt2)
  output, status = Open3.capture2(env, sdk_setup_command, chdir: root)
  abort 'Expected SDK setup to reuse the installed platform and Build-Tools' unless status.success? && output.empty?
end

def documented_checks_match?(guide, command)
  normalized = guide.gsub("\r\n", "\n")
  normalized[/^## Run the checks\n[^#]*?^```sh\n(.*?)^```/m, 1]&.strip == command
end

check_command = check_step.fetch('run')
["\n", "\r\n"].each do |eol|
  guide = ->(command) { ['## Run the checks', '', '```sh', command, '```'].join(eol) }
  abort "Expected the check command with #{eol.inspect} line endings" unless
    documented_checks_match?(guide.call('./scripts/check.sh'), check_command)
  abort 'Expected a changed command to fail' if documented_checks_match?(guide.call('./gradlew test'), check_command)
  abort 'Expected a missing command to fail' if documented_checks_match?(guide.call(''), check_command)
end

guide = File.read(File.join(root, 'CONTRIBUTING.md'))
abort 'Expected the documented local checks to match CI' unless documented_checks_match?(guide, check_command)
