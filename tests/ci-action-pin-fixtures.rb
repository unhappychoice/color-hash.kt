require 'fileutils'
require 'open3'
require 'tmpdir'

root = File.expand_path('..', __dir__)
Dir.mktmpdir('.action-pins-test.', root) do |dir|
  checker = 'tests/ci-action-pins.sh'
  FileUtils.mkdir_p(File.join(dir, 'tests'))
  FileUtils.cp(File.join(root, checker), File.join(dir, checker))
  FileUtils.mkdir_p(File.join(dir, '.github/workflows'))
  sha = 'a' * 40
  path = '.github/workflows/ci.yml'
  workflow = <<~YAML
    jobs:
      build:
        runs-on: ubuntu-latest
        steps:
          - uses: actions/checkout@#{sha} # v7.0.1
            with: { uses: value }
          - run: echo ok
            env:
              uses: value
          - { uses: actions/setup-java@#{sha} } # v6.3.0
      deploy:
        uses: owner/repo/.github/workflows/deploy.yml@#{sha} # v1.0.0
  YAML
  File.write(File.join(dir, path), workflow)
  output, status = Open3.capture2('sh', checker, chdir: dir)
  abort "Expected pinned steps and jobs to pass: #{output}" unless status.success?

  { 'pages.yml' => 'v5 # v5.0.1', 'pages.yaml' => sha }.each do |name, ref|
    pages = ".github/workflows/#{name}"
    File.write(File.join(dir, pages), <<~YAML)
      jobs:
        publish:
          steps:
            - uses: actions/deploy-pages@#{ref}
    YAML
    output, status = Open3.capture2('sh', checker, chdir: dir)
    abort "Expected a pin error at #{pages}:4" unless !status.success? && output.start_with?("#{pages}:4:")
    File.delete(File.join(dir, pages))
  end

  { 'setup-java' => 10, 'deploy.yml' => 12 }.each do |action, line|
    File.write(File.join(dir, path), workflow.sub("#{action}@#{sha}", "#{action}@v1"))
    output, status = Open3.capture2('sh', checker, chdir: dir)
    abort "Expected a pin error at #{path}:#{line}" unless !status.success? && output.start_with?("#{path}:#{line}:")
  end

  aliased = <<~YAML
    env: &step
      uses: actions/checkout@#{sha} # v7.0.1
    jobs:
      test:
        runs-on: ubuntu-latest
        steps:
          - *step
          - uses: actions/setup-java@#{sha} # v6.3.0
  YAML
  File.write(File.join(dir, path), aliased)
  output, status = Open3.capture2('sh', checker, chdir: dir)
  abort "Expected a pinned aliased step to pass: #{output}" unless status.success?

  ['v7', sha].each do |ref|
    File.write(File.join(dir, path), aliased.sub("#{sha} # v7.0.1", ref))
    output, status = Open3.capture2('sh', checker, chdir: dir)
    unless !status.success? && output.start_with?("#{path}:2:") && output.include?("actions/checkout@#{ref}")
      abort "Expected a pin error for the aliased checkout step at #{path}:2: #{output}"
    end
  end
end
