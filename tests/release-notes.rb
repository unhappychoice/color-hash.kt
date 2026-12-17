require 'fileutils'
require 'open3'
require 'tmpdir'

root = File.expand_path('..', __dir__)
notes_script = 'scripts/release-notes.rb'
notes, status = Open3.capture2('ruby', notes_script, '0.2.0', chdir: root)
abort 'Expected notes for only the requested version' unless
  status.success? && notes.start_with?("## Release 0.2.0\n\n- Configured Maven publishing") &&
  !notes.include?('## [') && !notes.include?('Hue interpolation now divides')
notes, error, status = Open3.capture3('ruby', notes_script, '999.999.999', chdir: root)
abort 'Expected a missing version to fail without writing notes' unless
  !status.success? && notes.empty? && error.include?('999.999.999')

Dir.mktmpdir('.release-notes-test.', root) do |dir|
  FileUtils.mkdir(File.join(dir, 'scripts'))
  FileUtils.cp(File.join(root, notes_script), File.join(dir, notes_script))
  changelog = File.join(dir, 'CHANGELOG.md')
  heading = "## [1.2.3](url)\n"
  next_release = "## [1.2.2](url)\n\n- Older fix\n"
  examples = [
    <<~'MARKDOWN',
      Example:
      ```sh
      ## Setup
      echo test
      ```

      - Bug fix
    MARKDOWN
    <<~'MARKDOWN'
      Example:
        ~~~~markdown
      ~~~
      ```
      ## [1.2.3](url)
        ~~~~~

      - Bug fix
    MARKDOWN
  ]
  examples.each do |example|
    File.write(changelog, "#{heading}\n#{example}\n#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort 'Expected the complete fenced example and only the requested release' unless
      status.success? && notes == "## Release 1.2.3\n\n#{example}"
  end

  invalid = {
    missing: "```markdown\n#{heading}Example\n```\n",
    empty: "#{heading}\n  \n",
    duplicate: "#{heading}First\n#{heading}Second\n"
  }
  invalid.each do |kind, content|
    File.write(changelog, content + next_release)
    notes, error, status = Open3.capture3('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected #{kind} release to fail without writing notes" unless
      !status.success? && notes.empty? && error.include?('1.2.3')
  end
end
