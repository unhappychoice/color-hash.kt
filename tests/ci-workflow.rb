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
setup_index = steps.index { |step| step['name'] == 'Set up Kotlin compiler' }
cache = steps.fetch(setup_index - 1)
setup = steps.fetch(setup_index)
version_key = 'KOTLIN_COMPILER_VERSION'
abort 'Expected a standalone Kotlin compiler version in the test job' unless
  job.dig('env', version_key)&.match?(/\A\d+\.\d+\.\d+\z/) &&
  [cache, setup].none? { |step| step.fetch('env', {}).key?(version_key) }
archive = "kotlin-compiler-${{ env.#{version_key} }}.zip"
abort 'Expected the Kotlin compiler ZIP to be cached in the setup directory' unless
  cache['uses']&.start_with?('actions/cache@') && cache.dig('with', 'key') == archive &&
  setup['working-directory'] == '${{ runner.temp }}' && cache.dig('with', 'path') == "#{setup['working-directory']}/#{archive}"

def compiler_download?(download, version_ref)
  url = "https://github.com/JetBrains/kotlin/releases/download/v#{version_ref}/${archive}"
  download.end_with?("--output \"$archive\" \"#{url}\"")
end

version_ref = '${' + version_key + '}'
kotlin_setup = setup.fetch('run')
assignment, guard, download, close, checksum, extract = kotlin_setup.gsub(/\s*\\\n\s*/, ' ').lines.map(&:strip)
abort 'Expected only the download to be skipped for a cached compiler ZIP' unless
  assignment == %Q(archive="kotlin-compiler-#{version_ref}.zip") &&
  guard == 'if [ ! -f "$archive" ]; then' && close == 'fi'
abort 'Expected the Kotlin compiler download to use the declared version and archive' unless
  compiler_download?(download, version_ref)
abort 'Expected a mismatched Kotlin release URL to fail validation' if
  compiler_download?(download.sub("/v#{version_ref}/", '/v2.4.0/'), version_ref)
retry_options = ['--retry 3', '--max-time 60', '--retry-max-time 180']
abort 'Expected Kotlin downloads to retry with a 60-second transfer limit and a 180-second retry window' unless
  download&.start_with?('curl ') && retry_options.all? { |option| download.include?(" #{option} ") }
abort 'Expected the Kotlin ZIP checksum to be verified before extraction' unless
  checksum&.match?(/\Aecho "[0-9a-f]{64}  \$archive" \| sha256sum --check\z/) && extract == 'unzip -q "$archive"'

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

def unconditional?(step)
  !step.key?('if')
end

sdk_setup = steps.find { |step| step['run'] == sdk_setup_command }
abort 'Expected Android SDK setup to run unconditionally' unless unconditional?(sdk_setup)
abort 'Expected project checks to run unconditionally' unless unconditional?(check_step)

["github.event_name == 'push'", "github.ref_type == 'tag'"].each do |condition|
  abort "Expected project checks restricted by #{condition} to fail validation" if
    unconditional?(check_step.merge('if' => condition))
end

def propagates_failure?(config)
  config.fetch('continue-on-error', false) == false
end

{ 'project check step' => check_step, 'test job' => job }.each do |name, config|
  abort "Expected the #{name} to propagate failures" unless propagates_failure?(config)
  abort "Expected continue-on-error on the #{name} to fail validation" if
    propagates_failure?(config.merge('continue-on-error' => true))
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

def documented_compiler?(guide, version_key)
  guide.include?("Install the Kotlin compiler version specified by `#{version_key}` in [CI](.github/workflows/ci.yml)")
end

guide = File.read(File.expand_path('../CONTRIBUTING.md', __dir__))
abort 'Expected the contributor guide to reference the CI compiler version' unless documented_compiler?(guide, version_key)
abort 'Expected a stale compiler version in the contributor guide to fail validation' if
  documented_compiler?(guide.sub(version_key, '2.4.0'), version_key)
abort 'Expected the documented local checks to match CI' unless documented_checks_match?(guide, check_command)

documentation = YAML.safe_load_file(File.expand_path('../.github/workflows/pages.yml', __dir__))
abort 'Expected documentation builds and deployments to run serially per ref' unless
  documentation.dig('concurrency', 'group') == 'github-pages-${{ github.ref }}' &&
  documentation.dig('concurrency', 'cancel-in-progress') == false

pages = documentation.fetch('jobs')
build = pages.fetch('build')
{ 'CI' => job, 'Pages' => build }.each do |name, build_job|
  checkouts = build_job.fetch('steps').select { |step| step['uses']&.start_with?('actions/checkout@') }
  abort "Expected #{name} to check out without persisting credentials" unless
    checkouts.one? && checkouts.first.dig('with', 'persist-credentials') == false
end

abort 'Expected pull requests to build documentation' unless
  documentation.dig('on', 'pull_request', 'branches') == ['master'] && !build.key?('if')
steps = build.fetch('steps')
python_setup = steps.find { |step| step['uses']&.start_with?('actions/setup-python@') }
abort 'Expected the documentation build to cache pip dependencies using requirements.txt' unless
  python_setup&.dig('with', 'cache') == 'pip' &&
  python_setup.dig('with', 'cache-dependency-path') == 'requirements.txt'

docs = steps.find { |step| step['run']&.start_with?('python -m mkdocs build --strict') }
status = steps.find { |step| step['id'] == 'pages' }
upload = steps.find { |step| step['uses']&.start_with?('actions/upload-pages-artifact@') }
abort 'Expected a strict documentation build before checking Pages on master' unless
  docs && !docs.key?('if') && status&.fetch('if') == "github.ref == 'refs/heads/master'" &&
  steps.index(docs) < steps.index(status)
abort 'Expected Pages uploads and deployments only when Pages is enabled' unless
  upload&.fetch('if') == "steps.pages.outputs.enabled == 'true'" &&
  build.dig('outputs', 'pages_enabled') == '${{ steps.pages.outputs.enabled }}' &&
  pages.dig('deploy', 'needs') == 'build' && pages.dig('deploy', 'if') == "needs.build.outputs.pages_enabled == 'true'"
