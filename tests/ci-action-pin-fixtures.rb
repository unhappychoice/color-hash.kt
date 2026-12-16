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
