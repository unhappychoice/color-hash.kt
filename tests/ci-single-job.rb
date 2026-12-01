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
  %r{\A\./gradlew assembleDebugUnitTest\b},
  %r{\A\./gradlew test :lib:verifyCoverage\b},
  %r{\A\./gradlew :lib:jacoco\b},
  %r{\Acodecov/codecov-action@}
]
commands = steps.map { |step| step['uses'] || step.fetch('run') }
tracked_commands = commands.select { |command| expected.any? { |pattern| pattern.match?(command) } }

abort 'Expected each CI setup, assembly, test, and coverage step once and in order' unless
  tracked_commands.size == expected.size &&
  expected.zip(tracked_commands).all? { |pattern, command| pattern.match?(command) }

guide = File.read(File.expand_path('../CONTRIBUTING.md', __dir__))
documented_checks = guide[/^## Run the checks\n\n```sh\n(.*?)^```$/m, 1]
report_path = job.fetch('env').fetch('JACOCO_XML_REPORT')
local_checks = ["JACOCO_XML_REPORT=#{report_path}", *steps.filter_map { |step| step['run'] }]
abort 'Expected the contributor guide to match the CI build, test, and coverage commands' unless
  documented_checks&.strip == local_checks.map(&:strip).join("\n")
