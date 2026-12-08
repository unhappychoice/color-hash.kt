require 'yaml'

workflow = YAML.safe_load_file(File.expand_path('../.github/workflows/ci.yml', __dir__))
jobs = workflow.fetch('jobs')
abort 'Expected a single CI job' unless jobs.size == 1

job = jobs.values.first
abort 'Expected the CI job to run independently on Ubuntu' unless
  job['runs-on'] == 'ubuntu-latest' && !job.key?('needs')

steps = job.fetch('steps')
expected = [
  %r{\Aactions/checkout@},
  %r{\Aactions/setup-java@},
  %r{\Agradle/actions/setup-gradle@},
  %r{\A\./tests/jitpack-content-filter\.sh\z},
  %r{\A\./gradlew spotlessCheck\z},
  %r{\A\./gradlew assembleDebugUnitTest :lib:assembleDebugAndroidTest :lib:assembleRelease\z},
  %r{\A\./gradlew :lib:lintDebug\b},
  %r{\A\./gradlew test :lib:verifyCoverage\b},
  %r{\A\./gradlew :lib:jacoco\b},
  %r{\Acodecov/codecov-action@}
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
ci_checks = ci_checks.gsub('"$JACOCO_XML_REPORT"', job.fetch('env').fetch('JACOCO_XML_REPORT'))

abort 'Expected the documented local checks to match CI' unless
  documented_checks && documented_checks.lines.map(&:strip) == ci_checks.lines.map(&:strip).reject(&:empty?)
