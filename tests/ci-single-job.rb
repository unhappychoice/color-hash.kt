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
  %r{\A\./scripts/check\.sh\z},
  %r{\Acodecov/codecov-action@}
]
commands = steps.map { |step| step['uses'] || step.fetch('run') }
tracked_commands = commands.select { |command| expected.any? { |pattern| pattern.match?(command) } }

abort 'Expected checkout, JDK and Gradle setup, ./scripts/check.sh, and Codecov upload once and in order' unless
  tracked_commands.size == expected.size &&
  expected.zip(tracked_commands).all? { |pattern, command| pattern.match?(command) }
