require 'yaml'

workflow = YAML.safe_load_file(File.expand_path('../.github/workflows/ci.yml', __dir__))
jobs = workflow.fetch('jobs')
abort 'Expected only the test and Codecov jobs' unless jobs.keys.sort == %w[codecov test]
abort 'Expected permissions to be declared per job' if workflow.key?('permissions')

job = jobs.fetch('test')
abort 'Expected the test job to run on Ubuntu for every CI event' unless
  job['runs-on'] == 'ubuntu-latest' && (job.keys & %w[if needs]).empty?
abort 'Expected read-only contents access in the test job' unless job['permissions'] == { 'contents' => 'read' }

steps = job.fetch('steps')
push_to_master = "github.event_name == 'push' && github.ref == 'refs/heads/master'"
report = job.fetch('env').fetch('JACOCO_XML_REPORT')
artifact = { 'name' => 'jacoco-xml' }
store_report = steps.last
abort 'Expected the test job to store only the JaCoCo XML on pushes to master' unless
  store_report['uses']&.start_with?('actions/upload-artifact@') &&
  store_report['if'] == push_to_master &&
  store_report['with'] == artifact.merge(
    'path' => '${{ env.JACOCO_XML_REPORT }}',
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
  %r{\A\./tests/jitpack-content-filter\.sh\z},
  %r{\A\./gradlew spotlessCheck\z},
  %r{\A\./gradlew assembleDebugUnitTest :lib:assembleDebugAndroidTest :lib:assembleRelease\z},
  %r{\A\./gradlew :lib:lintDebug\b},
  %r{\A\./gradlew test :lib:verifyCoverage\b},
  %r{\A\./gradlew :lib:jacoco\b}
]
commands = steps.map { |step| step['uses'] || step.fetch('run') }
tracked_commands = commands.select { |command| expected.any? { |pattern| pattern.match?(command) } }

abort 'Expected each CI setup, JitPack filter, formatting, release and test assembly, lint, test, and coverage step once and in order' unless
  tracked_commands.size == expected.size &&
  expected.zip(tracked_commands).all? { |pattern, command| pattern.match?(command) }

guide = File.read(File.expand_path('../CONTRIBUTING.md', __dir__))
documented_checks = guide[/^## Run the checks\n[^#]*?^```sh\n(.*?)^```/m, 1]
setup_steps = ['Set up Android SDK Platform 35', 'Set up Kotlin compiler']
ci_checks = steps.reject { |step| setup_steps.include?(step['name']) }
                 .filter_map { |step| step['run'] }.join("\n")
ci_checks = ci_checks.gsub('"$JACOCO_XML_REPORT"', report)

abort 'Expected the documented local checks to match CI' unless
  documented_checks && documented_checks.lines.map(&:strip) == ci_checks.lines.map(&:strip).reject(&:empty?)
