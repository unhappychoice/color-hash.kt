require 'open3'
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

def required_step(steps, description, &matches)
  candidates = steps.select(&matches)
  abort "Missing required step: #{description}" if candidates.empty?
  abort "Ambiguous required step: #{description} (#{candidates.size} matches)" unless candidates.one?

  candidates.first
end

def required_action(steps, action)
  required_step(steps, action) { |step| step['uses']&.start_with?("#{action}@") }
end

def required_command(steps, command)
  required_step(steps, command) { |step| step['run'] == command }
end

steps = job.fetch('steps')
checkout = required_action(steps, 'actions/checkout')
java = required_action(steps, 'actions/setup-java')
gradle = required_action(steps, 'gradle/actions/setup-gradle')
sdk_setup = required_command(steps, 'sh scripts/setup-android-sdk.sh')
setup = required_command(steps, 'sh scripts/setup-kotlin-compiler.sh')
check_step = required_command(steps, './scripts/check.sh')
notes_step = required_command(steps, 'ruby scripts/release-notes.rb "$GITHUB_REF_NAME" >> "$GITHUB_STEP_SUMMARY"')

version_key = 'KOTLIN_COMPILER_VERSION'
archive = "kotlin-compiler-${{ env.#{version_key} }}.zip"
archive_path = "${{ runner.temp }}/#{archive}"
cache = required_step(steps, 'Kotlin compiler cache') do |step|
  step['uses']&.start_with?('actions/cache@') &&
    (step.dig('with', 'key') == archive || step.dig('with', 'path') == archive_path)
end
abort 'Expected a standalone Kotlin compiler version in the test job' unless
  job.dig('env', version_key)&.match?(/\A\d+\.\d+\.\d+\z/) &&
  [cache, setup].none? { |step| step.fetch('env', {}).key?(version_key) }
abort 'Expected the Kotlin compiler ZIP to be cached in the setup directory' unless
  cache.dig('with', 'key') == archive && cache.dig('with', 'path') == archive_path
abort 'Expected the Kotlin compiler setup script to run unconditionally' if setup.key?('if')

abort 'Expected release version checks to use the pushed tag' unless
  check_step.dig('env', 'EXPECTED_RELEASE_VERSION') == "${{ github.ref_type == 'tag' && github.ref_name || '' }}"

abort 'Expected release notes to run on tags' unless notes_step['if'] == "github.ref_type == 'tag'"

push_to_master = "github.event_name == 'push' && github.ref == 'refs/heads/master'"
report = 'lib/build/reports/jacoco/jacoco/jacoco.xml'
artifact = { 'name' => File.basename(report) }
store_report = required_step(steps, 'JaCoCo XML upload') do |step|
  step['uses']&.start_with?('actions/upload-artifact@') &&
    (step.dig('with', 'name') == artifact['name'] || step.dig('with', 'path') == report)
end
abort 'Expected the test job to store the unarchived JaCoCo XML by filename on pushes to master' unless
  store_report['if'] == push_to_master &&
  store_report['with'] == artifact.merge(
    'path' => report,
    'archive' => false,
    'if-no-files-found' => 'error',
    'overwrite' => true
  )
abort 'Expected the test job to contain no Codecov action' if
  steps.any? { |step| step['uses']&.start_with?('codecov/codecov-action@') }

setup_steps = [checkout, java, gradle, sdk_setup, setup, check_step]
abort 'Expected checkout, JDK, Gradle, Android SDK, Kotlin compiler and project checks in order' unless
  setup_steps.each_cons(2).all? { |first, second| steps.index(first) < steps.index(second) }
abort 'Expected the Kotlin compiler cache before compiler setup' unless steps.index(cache) < steps.index(setup)
abort 'Expected release notes after project checks' unless steps.index(check_step) < steps.index(notes_step)
abort 'Expected the JaCoCo XML upload after project checks' unless steps.index(check_step) < steps.index(store_report)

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

def unconditional?(step)
  !step.key?('if')
end

abort 'Expected Android SDK setup to run unconditionally' unless unconditional?(sdk_setup)
abort 'Expected project checks to run unconditionally' unless unconditional?(check_step)

["github.event_name == 'push'", "github.ref_type == 'tag'"].each do |condition|
  abort "Expected project checks restricted by #{condition} to fail validation" if
    unconditional?(check_step.merge('if' => condition))
end

def propagates_failure?(config)
  config.fetch('continue-on-error', false) == false
end

{
  'Kotlin compiler setup' => setup,
  'project check step' => check_step,
  'release notes step' => notes_step,
  'Codecov upload step' => upload_report,
  'Codecov upload job' => codecov,
  'test job' => job
}.each do |name, config|
  abort "Expected the #{name} to propagate failures" unless propagates_failure?(config)
  abort "Expected continue-on-error on the #{name} to fail validation" if
    propagates_failure?(config.merge('continue-on-error' => true))
end

def documented_compiler?(guide, version_key)
  guide.split(/\r?\n(?:\r?\n|\d+\. )/).any? do |item|
    item.include?("`#{version_key}`") && item.match?(%r{\[[^\]]+\]\(\.github/workflows/ci\.yml\)})
  end
end

["\n", "\r\n"].each do |eol|
  setup = ['1. Use the Kotlin compiler version from [the workflow](.github/workflows/ci.yml)',
           "   specified by `#{version_key}`.", '2. See [CI](.github/workflows/ci.yml).'].join(eol)
  abort 'Expected reworded compiler instructions to pass' unless documented_compiler?(setup, version_key)
  abort 'Expected a stale compiler version to fail' if documented_compiler?(setup.sub(version_key, '2.4.0'), version_key)
  abort 'Expected a stale compiler workflow to fail' if documented_compiler?(setup.sub('ci.yml', 'pages.yml'), version_key)
end

guide_path = File.expand_path('../CONTRIBUTING.md', __dir__)
guide = File.read(guide_path)
abort 'Expected the contributor guide to reference the CI compiler version' unless documented_compiler?(guide, version_key)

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

documentation_paths = %w[docs/** mkdocs.yml requirements.txt .github/workflows/pages.yml]
%w[pull_request push].each do |event|
  trigger = documentation.dig('on', event)
  abort "Expected documentation #{event} on master" unless trigger&.dig('branches') == ['master']
  abort "Expected documentation #{event} paths to match the contributor guide" unless
    trigger['paths']&.sort == documentation_paths.sort
end
abort 'Expected the documentation build to run unconditionally' unless unconditional?(build)
abort 'Expected the documentation build job to propagate failures' unless propagates_failure?(build)
steps = build.fetch('steps')
python_setup = required_action(steps, 'actions/setup-python')
abort 'Expected Python setup to run unconditionally' unless unconditional?(python_setup)
abort 'Expected Python setup to propagate failures' unless propagates_failure?(python_setup)
abort 'Expected the documentation build to cache pip dependencies using requirements.txt' unless
  python_setup.dig('with', 'cache') == 'pip' &&
  python_setup.dig('with', 'cache-dependency-path') == 'requirements.txt'

site_dir = '_site'
install = required_command(steps, 'python -m pip install -r requirements.txt')
docs = required_command(steps, "python -m mkdocs build --strict --site-dir #{site_dir}")
abort 'Expected Python setup, dependency installation and MkDocs build in order' unless
  steps.index(python_setup) < steps.index(install) && steps.index(install) < steps.index(docs)
abort 'Expected documentation dependency installation to run unconditionally' unless unconditional?(install)
abort 'Expected documentation dependency installation to propagate failures' unless propagates_failure?(install)

status = steps.find { |step| step['id'] == 'pages' }
upload = required_action(steps, 'actions/upload-pages-artifact')
abort 'Expected a strict documentation build before checking Pages on master' unless
  !docs.key?('if') && status&.fetch('if') == "github.ref == 'refs/heads/master'" &&
  steps.index(docs) < steps.index(status)
abort 'Expected the documentation build step to propagate failures' unless propagates_failure?(docs)
abort 'Expected the Pages status step to propagate failures' unless propagates_failure?(status)
abort 'Expected the Pages status check before artifact upload' unless steps.index(status) < steps.index(upload)
abort "Expected Pages to upload #{site_dir}" unless upload.dig('with', 'path') == site_dir
deploy = pages.fetch('deploy')
deployment = required_action(deploy.fetch('steps'), 'actions/deploy-pages')
abort 'Expected the Pages deployment job to propagate failures' unless propagates_failure?(deploy)
abort 'Expected actions/deploy-pages to run unconditionally' unless unconditional?(deployment)
abort 'Expected the Pages deployment step to propagate failures' unless propagates_failure?(deployment)
abort 'Expected Pages uploads and deployments only when Pages is enabled' unless
  upload.fetch('if') == "steps.pages.outputs.enabled == 'true'" &&
  build.dig('outputs', 'pages_enabled') == '${{ steps.pages.outputs.enabled }}' &&
  deploy['needs'] == 'build' && deploy['if'] == "needs.build.outputs.pages_enabled == 'true'"

parser = File.expand_path('../scripts/CheckedExample.java', __dir__)
command, status = Open3.capture2('java', parser, 'local-checks', guide_path, 'sh')
abort 'Expected the documented local checks to match CI' unless status.success? && command.strip == check_step.fetch('run')
