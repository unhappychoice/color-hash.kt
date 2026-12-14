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

expected = [
  %r{\Aactions/checkout@},
  %r{\Aactions/setup-java@},
  %r{\Agradle/actions/setup-gradle@},
  /sdkmanager.*"platforms;android-35" "build-tools;36\.0\.0"/,
  %r{\A\./scripts/check\.sh\z}
]
commands = steps.map { |step| step['uses'] || step.fetch('run') }
tracked_commands = commands.select { |command| expected.any? { |pattern| pattern.match?(command) } }

abort 'Expected checkout, JDK, Gradle and Android SDK setup, and ./scripts/check.sh once and in order' unless
  tracked_commands.size == expected.size &&
  expected.zip(tracked_commands).all? { |pattern, command| pattern.match?(command) }

guide = File.read(File.expand_path('../CONTRIBUTING.md', __dir__))
documented_checks = guide[/^## Run the checks\n[^#]*?^```sh\n(.*?)^```/m, 1]
abort 'Expected the documented local checks to match CI' unless
  documented_checks&.strip == './scripts/check.sh'
