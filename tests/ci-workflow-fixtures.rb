require 'fileutils'
require 'open3'
require 'tmpdir'
require 'yaml'

root = File.expand_path('..', __dir__)
path = '.github/workflows/ci.yml'
workflow = YAML.safe_load_file(File.join(root, path))
steps = workflow.dig('jobs', 'test', 'steps')
cache = steps.find do |step|
  step['uses']&.start_with?('actions/cache@') &&
    step.dig('with', 'key') == 'kotlin-compiler-${{ env.KOTLIN_COMPILER_VERSION }}.zip'
end
setup = steps.find { |step| step['run'] == 'sh scripts/setup-kotlin-compiler.sh' }
checks = steps.find { |step| step['run'] == './scripts/check.sh' }
notes = steps.find { |step| step['run']&.start_with?('ruby scripts/release-notes.rb ') }
upload = steps.find do |step|
  step['uses']&.start_with?('actions/upload-artifact@') && step.dig('with', 'name') == 'jacoco.xml'
end

Dir.mktmpdir('.ci-workflow-test.', root) do |dir|
  checker = 'tests/ci-workflow.rb'
  pages_path = '.github/workflows/pages.yml'
  [checker, 'scripts/CheckedExample.java', 'CONTRIBUTING.md', pages_path].each do |file|
    FileUtils.mkdir_p(File.join(dir, File.dirname(file)))
    FileUtils.cp(File.join(root, file), File.join(dir, file))
  end

  check = lambda do |error|
    output, status = Open3.capture2e(RbConfig.ruby, checker, chdir: dir)
    if error
      abort "Expected #{error.inspect}, got #{output.inspect}" unless !status.success? && output.include?(error)
    else
      abort "Expected valid workflow: #{output}" unless status.success?
    end
  end

  validate = lambda do |fixture, error = nil|
    workflow['jobs']['test']['steps'] = fixture
    File.write(File.join(dir, path), YAML.dump(workflow))
    check.call(error)
  end

  layout = steps.map { |step| step == setup ? step.merge('name' => 'Install Kotlin') : step }
  [cache, checks, upload].each { |step| layout.insert(layout.index(step) + 1, { 'run' => 'echo ready' }) }
  layout << cache.merge('with' => { 'key' => 'other', 'path' => 'other' })
  layout << upload.merge('with' => { 'name' => 'other', 'path' => 'other' })
  validate.call(layout)

  [cache, setup, checks, notes, upload].each do |step|
    validate.call(steps - [step], 'Missing required step')
    validate.call(steps + [YAML.safe_load(YAML.dump(step))], 'Ambiguous required step')
  end

  %w[key path].each do |field|
    invalid = cache.merge('with' => cache.fetch('with').merge(field => 'wrong'))
    validate.call(steps.map { |step| step == cache ? invalid : step }, 'Expected the Kotlin compiler ZIP')
  end

  ignored_notes = notes.merge('continue-on-error' => true)
  validate.call(steps.map { |step| step == notes ? ignored_notes : step }, 'release notes step to propagate failures')

  uncached = steps - [cache]
  validate.call(uncached.insert(uncached.index(setup) + 1, cache), 'cache before compiler setup')
  [
    [setup, checks, 'Kotlin compiler and project checks in order'],
    [checks, notes, 'release notes after project checks'],
    [checks, upload, 'JaCoCo XML upload after project checks']
  ].each do |before, step, error|
    reordered = steps - [step]
    validate.call(reordered.insert(reordered.index(before), step), error)
  end

  validate.call(steps)
  [
    [path, 'codecov', 'uses', 'codecov/codecov-action@', 'Codecov upload'],
    [pages_path, 'build', 'run', 'python -m mkdocs build --strict', 'documentation build'],
    [pages_path, 'deploy', 'uses', 'actions/deploy-pages@', 'Pages deployment']
  ].each do |file, job, field, prefix, name|
    %w[step job].each do |scope|
      fixture = YAML.safe_load_file(File.join(root, file))
      config = fixture.dig('jobs', job)
      if scope == 'step'
        config = config.fetch('steps').find { |candidate| candidate[field]&.start_with?(prefix) }
      end
      config['continue-on-error'] = true
      File.write(File.join(dir, file), YAML.dump(fixture))
      check.call("#{name} #{scope} to propagate failures")
    end
    FileUtils.cp(File.join(root, file), File.join(dir, file))
  end

  guide_path = File.join(dir, 'CONTRIBUTING.md')
  command = checks.fetch('run')
  ["\n", "\r\n"].each do |eol|
    heading = ['1. Use the Kotlin compiler version from [the workflow](.github/workflows/ci.yml)',
               '   specified by `KOTLIN_COMPILER_VERSION`.', '', '## Run project checks', '']
    example = ['<!-- checked-example: local-checks -->', '', '```sh', command, '```'].join(eol)
    changed = example.sub(command, './gradlew test')
    fenced = ['~~~~', example, '~~~~'].join(eol)
    unrelated = ['```sh', command, '```'].join(eol)
    validate_guide = lambda do |body, error = nil|
      File.binwrite(guide_path, [*heading, body].join(eol))
      check.call(error)
    end

    validate_guide.call(example)
    validate_guide.call([fenced, example].join(eol))
    mismatch = 'Expected the documented local checks to match CI'
    validate_guide.call([changed, unrelated].join(eol), mismatch)
    validate_guide.call(example.sub(command, ''), mismatch)
    validate_guide.call([example, example].join(eol), mismatch)
    validate_guide.call([fenced, changed].join(eol), mismatch)
    validate_guide.call(fenced, mismatch)
  end
  FileUtils.cp(File.join(root, 'CONTRIBUTING.md'), guide_path)

  validate_pages = lambda do |error, &change|
    pages = YAML.safe_load_file(File.join(root, pages_path))
    change.call(pages)
    File.write(File.join(dir, pages_path), YAML.dump(pages))
    check.call(error)
  end

  install = 'python -m pip install -r requirements.txt'
  validate_pages.call('Missing required step: actions/setup-python') do |pages|
    pages.dig('jobs', 'build', 'steps').reject! { |step| step['uses']&.start_with?('actions/setup-python@') }
  end
  validate_pages.call('Ambiguous required step: actions/setup-python') do |pages|
    build_steps = pages.dig('jobs', 'build', 'steps')
    install_index = build_steps.index { |step| step['run'] == install }
    build_steps.insert(install_index, { 'uses' => 'actions/setup-python@v6', 'with' => { 'python-version' => '3.12' } })
  end

  validate_pages.call("Missing required step: #{install}") do |pages|
    pages.dig('jobs', 'build', 'steps').reject! { |step| step['run'] == install }
  end

  [['uses', 'actions/setup-python@'], ['run', 'python -m mkdocs build']].each do |field, prefix|
    validate_pages.call('Expected Python setup, dependency installation and MkDocs build in order') do |pages|
      build_steps = pages.dig('jobs', 'build', 'steps')
      first = build_steps.index { |step| step['run'] == install }
      second = build_steps.index { |step| step[field]&.start_with?(prefix) }
      build_steps[first], build_steps[second] = build_steps[second], build_steps[first]
    end
  end

  [
    ['uses', 'actions/setup-python@', { 'if' => false }, 'Expected Python setup to run unconditionally'],
    ['uses', 'actions/setup-python@', { 'continue-on-error' => true }, 'Expected Python setup to propagate failures'],
    ['run', install, { 'if' => false }, 'Expected documentation dependency installation to run unconditionally'],
    ['run', install, { 'continue-on-error' => true }, 'Expected documentation dependency installation to propagate failures'],
    ['run', 'python -m mkdocs build', { 'run' => 'python -m mkdocs build --strict --site-dir build/docs' },
     'Missing required step: python -m mkdocs build --strict --site-dir _site'],
    ['id', 'pages', { 'continue-on-error' => true }, 'Expected the Pages status step to propagate failures'],
    ['uses', 'actions/upload-pages-artifact@', { 'with' => { 'path' => 'build/docs' } },
     'Expected Pages to upload _site']
  ].each do |field, prefix, change, error|
    validate_pages.call(error) do |pages|
      build_steps = pages.dig('jobs', 'build', 'steps')
      build_steps.find { |step| step[field]&.start_with?(prefix) }.merge!(change)
    end
  end

  validate_deployment = lambda do |error, &change|
    validate_pages.call(error) do |pages|
      deploy_steps = pages.dig('jobs', 'deploy', 'steps')
      deployment = deploy_steps.find { |step| step['uses']&.start_with?('actions/deploy-pages@') }
      change.call(deploy_steps, deployment)
    end
  end

  validate_deployment.call('Expected actions/deploy-pages to run unconditionally') do |_, deployment|
    deployment['if'] = "github.ref != 'refs/heads/master'"
  end
  validate_deployment.call('Missing required step: actions/deploy-pages') do |deploy_steps, deployment|
    deploy_steps.delete(deployment)
  end
  validate_deployment.call('Ambiguous required step: actions/deploy-pages') do |deploy_steps, deployment|
    deploy_steps << { 'uses' => deployment.fetch('uses') }
  end
  validate_deployment.call(nil) do |deploy_steps|
    deploy_steps.unshift({ 'run' => 'echo ready', 'if' => 'success()' })
  end

  validate_pages.call(nil) do |pages|
    build_steps = pages.dig('jobs', 'build', 'steps')
    install_index = build_steps.index { |step| step['run'] == install }
    build_steps.insert(install_index + 1, { 'run' => 'echo installed' })
    build_steps.insert(install_index, { 'run' => 'echo installing' })
    status_index = build_steps.index { |step| step['id'] == 'pages' }
    build_steps.insert(status_index + 1, { 'run' => 'echo ready' })
  end

  validate_pages.call('Expected the Pages status check before artifact upload') do |pages|
    build_steps = pages.dig('jobs', 'build', 'steps')
    artifact = build_steps.find { |step| step['uses']&.start_with?('actions/upload-pages-artifact@') }
    build_steps.delete(artifact)
    build_steps.insert(build_steps.index { |step| step['id'] == 'pages' }, artifact)
  end

  %w[pull_request push].each do |event|
    error = "Expected documentation #{event} on master"
    validate_pages.call(error) { |pages| pages.fetch('on').delete(event) }
    validate_pages.call(error) { |pages| pages.fetch('on').fetch(event)['branches'] = ['other'] }
    %w[docs/** mkdocs.yml requirements.txt .github/workflows/pages.yml].each do |input|
      validate_pages.call("Expected documentation #{event} paths") do |pages|
        pages.fetch('on').fetch(event).fetch('paths').delete(input)
      end
    end
  end
end
