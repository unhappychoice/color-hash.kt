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

Dir.mktmpdir('release-notes', root) do |dir|
  FileUtils.mkdir_p(File.join(dir, 'scripts'))
  FileUtils.cp(File.join(root, notes_script), File.join(dir, notes_script))
  changelog = File.join(dir, 'CHANGELOG.md')
  heading = '## [1.2.3](https://example.com/release)'
  next_release = "## [1.2.2](url)\n\n- Older fix\n"
  sections = File.read(File.join(root, 'CHANGELOG.md')).split(/^## /)
  palette_notes = sections.find { |section| section.include?('docs/api-reference.md#fixed-rgb-palettes') }
  abort 'Expected a changelog section linking to the fixed RGB palettes' unless palette_notes

  File.write(changelog, palette_notes.sub(/\A.*/, heading))
  notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
  api_reference = 'https://github.com/unhappychoice/color-hash.kt/blob/master/docs/api-reference.md#fixed-rgb-palettes'
  abort 'Expected an absolute API reference link in the release summary' unless
    status.success? && notes.include?("[API reference](#{api_reference})")

  (1..3).each do |count|
    opener = '\\' * count + '<!--'
    body = count.odd? ? "- Render #{opener} literally.\n" : "- Shipped #{opener}\n## Draft\n-->\n"
    File.write(changelog, "#{heading}\n\n#{body}\n#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected the release boundary after #{count} backslashes" unless
      status.success? && notes == "## Release 1.2.3\n\n#{body}"
    notes, status = Open3.capture2('ruby', notes_script, '1.2.2', chdir: dir)
    abort "Expected the older release to be visible after #{count} backslashes" unless
      status.success? && notes == "## Release 1.2.2\n\n- Older fix\n"
  end

  definition = '[guide]: https://example.org/guide'
  examples = [
    "- First\n-\n  ## Details\n  Update the imports.\n",
    "-\n  Migration\n\n  ## Details\n",
    "- ```ruby\n  <!--\n  ```\n",
    "-   ```ruby\n    <!--\n    ```\n",
    "1. Migration\n   ~~~\n   <!--\n      ~~~\n",
    "- <textarea>\n-   sample\n  </textarea>\n  ## Details\n",
    "- Migration\n  <!--\n-   sample\n  -->\n  ## Details\n  Update the imports.\n",
    "- <pre>\n-   sample\n  </pre>\n  ## Details\n  Update the imports.\n",
    "-\n  ## Details\n  Update the imports.\n",
    "1.\n   ## Details\n   Update the imports.\n",
    "-     code example\n\n  ## Details\n  Update the imports.\n",
    <<~'MARKDOWN',
      > 1. Unmatched `
      lazy continuation
      > 2. Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Migration
        > - Example
        >   > Note

        ## Details
        Update the imports.
    MARKDOWN
    <<~'MARKDOWN',
      1. Migration
         > Note
         ## [1.2.2](url)
         Update the imports.
    MARKDOWN
    <<~'MARKDOWN',
      - Migration

        ## Details
        Update the imports.

      - Fixed rendering
    MARKDOWN
    <<~'MARKDOWN',
      1. Migration
         # Details
         ## [1.2.2](url)
         Update the imports.
    MARKDOWN
    "Shipped a fix.\n\n---\n\nMore details.\n",
    "- Shipped a fix.\n---\nMore details.\n",
    "> Example\n> ---\n",
    "- Example\n  ===\n",
    "```markdown\nTitle\n===\nSubtitle\n---\n```\n",
    "See the [migration guide][guide].\n\n#{definition}\n",
    "#{definition}\nShipped a fix.\n",
    "#{definition} with visible text\n",
    "    #{definition}\n",
    "`#{definition}`\n",
    "```markdown\n#{definition}\n```\n",
    <<~'MARKDOWN',
      Example:
        <pre>
      ## Setup
      example</pre>
      Shipped <!-- Draft
      ## Draft
      -->
    MARKDOWN
    <<~'MARKDOWN',
      Documented `open <!--
      </pre> marker` syntax.
    MARKDOWN
    "<pre>example</pre><!-- Draft\n## Draft\n-->\n- Shipped\n",
    "<pre>\n<!-- literal\n</pre> <!-- Draft\n## Draft\n-->\n- Shipped\n",
    "- <pre>\n  ## [1.2.2](url)\n  </pre>\n- Shipped\n",
    "1. <PRE class=example>\n   ## Setup\n   </PRE>\n- Shipped\n",
    <<~'MARKDOWN',
      - Parent
        - Example
          <pre>
          </pre><!-- Draft
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      Example:
      <PRE class="example">
      ## [1.2.2](url)
        example
      </Pre>

      - Shipped
    MARKDOWN
    "<textarea>\nTitle\n===\n## Sample\n</textarea>\n- Shipped\n",
    "<TEXTAREA rows=3>\n</pre>\n## [1.2.2](url)\n</Textarea>\n- Shipped\n",
    "New\n\n<script type=\"text/markdown\">\n## Example\n</script>\n\n- Fix\n",
    "<STYLE>\n</script>\n## [1.2.2](url)\n</Style>\n\n- Fix\n",
    <<~'MARKDOWN',
      <table>
      <tr><td>
      ## Example
      </td></tr>
      </table>

      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      <TABLE class="examples">
      <tr><td>
      ## [1.2.2](url)
      </td></tr>
      </Table>
    MARKDOWN
    "<pre>inline example</pre>\n",
    <<~'MARKDOWN',
      <pre>
      # Example
      ## Setup
      example
      </pre>

      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      <PRE class="markdown">
      ## [1.2.2](url)
      <!--
      ```
      </PRE>

      - Shipped
    MARKDOWN
    "    ## Setup\n    echo example\n",
    "<!-- Draft --> Shipped <!-- Details -->\n",
    "<!-- Draft\n--> Shipped\n",
    "`<!-- TODO -->`\n",
    "```html\n<!-- TODO -->\n```\n",
    "<!--\n##\t[1.2.3](url)\n-->\n- Shipped\n",
    "Example:\n\n    <!--\n\n- Fix\n",
    "Example:\n\n    <!-- Code example\nShipped <!-- Draft\n## Draft\n-->\n- Fix\n",
    "Example:\n\n\t<!--\n\n- Fix\n",
    "<!--\n## Draft\n    -->\n- Shipped\n",
    <<~'MARKDOWN',
      - Documented \<!-- and \\\<!-- as literal markers.
    MARKDOWN
    <<~'MARKDOWN',
      - Shipped \\<!--
      ## Draft
      -->
      - Another fix
    MARKDOWN
    <<~'MARKDOWN',
      - Documented the `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Documented `open <!--
        marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      - Use ``a ` literal <!--`` in examples.
    MARKDOWN
    <<~'MARKDOWN',
      - See `<!--` here. <!--
      ## Draft
      An unmatched ` inside the comment --> and `<!--` outside.
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      Unmatched `
      > Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      > Unmatched `
      >   >Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      > - Unmatched `
      > - Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      > > 1. Unmatched `
      > > 2. Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Parent
          - Unmatched `
          - Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Parent
        - Unmatched `
          ### Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Parent
        - Documented `open <!--
              ### marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      - Parent
          1. First
             - Unmatched `
          2. Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Parent
          - Documented `open <!--
            marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      Documented `open <!--
          - marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      > - Documented `open <!--
      >   marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      > Documented `open <!--
      lazy continuation
      > marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      Unmatched `
      <!-- Draft `
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      - Unmatched ` before <!--
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      - Unmatched ` before <!--

      A separate paragraph with a ` inside the comment.
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      > Unmatched `
      >
      > Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      > > Unmatched ` before <!--
      > >
      > > Another ` inside comment.
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      Documented `open <!--
      2. marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      3) Unmatched `
         continued
      4) Documented `<!--` marker.
    MARKDOWN
    <<~'MARKDOWN',
      - Escaped \` before <!--
        Draft ` text
      ## Draft
      -->
      - Shipped
    MARKDOWN
    <<~'MARKDOWN',
      Documented \\`open <!--
      marker\` syntax.
    MARKDOWN
    *['===', '--', '***', '---', '  _ _ _ _'].map do |separator|
      <<~MARKDOWN
        Unmatched ` before <!--
        #{separator}
        Another ` inside the comment.
        ## Draft
        -->
        - Shipped
      MARKDOWN
    end,
    <<~'MARKDOWN',
      Documented `open <!--
      **bold**
      marker` syntax.
    MARKDOWN
    <<~'MARKDOWN',
      Example:
      ```sh
      # Example
      ## Setup
        ## [1.2.3](url)
      echo test
      ```

      - Bug fix
    MARKDOWN
    <<~'MARKDOWN',
      Example:
        ~~~~markdown
      ~~~
      ```
      ## [1.2.3](url)
        ~~~~~

      - Bug fix
    MARKDOWN
    <<~'MARKDOWN',
      <!--
      # Draft
      ## Draft
      -->
      - Actual fix
    MARKDOWN
    <<~'MARKDOWN'
      <!-- Draft --> <!--
      ```markdown
      ## [1.2.3](url)
      -->
      - Shipped

      ```html
      <!--
      ```
    MARKDOWN
  ]
  examples.each do |example|
    File.write(changelog, "#{heading}\n\n#{example}\n#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort 'Expected the complete example and only the requested release' unless
      status.success? && notes == "## Release 1.2.3\n\n#{example}"
    notes, status = Open3.capture2('ruby', notes_script, '1.2.2', chdir: dir)
    abort 'Expected the older release to match independently' unless
      status.success? && notes == "## Release 1.2.2\n\n- Older fix\n"
  end

  File.write(changelog, "#{heading} <!--\n- Hidden draft\n-->\n- Shipped\n\n#{next_release}")
  notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
  abort 'Expected only the item after the heading comment' unless
    status.success? && notes == "## Release 1.2.3\n\n- Shipped\n"

  [
    "```markdown\n- sample\n  ```\n",
    "Shipped\n\n<!--\n- sample\n  -->\n",
    "Shipped <!--\n- sample\n  -->\n",
    "<pre>\n- sample\n  </pre>\n",
    "- Shipped\n\n-\n", "-\tShipped\n", "- - -\n"
  ].each do |body|
    File.write(changelog, "#{heading}\n\n#{body}\n  #{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected an indented release boundary after #{body.inspect}" unless
      status.success? && notes == "## Release 1.2.3\n\n#{body}"
    notes, status = Open3.capture2('ruby', notes_script, '1.2.2', chdir: dir)
    abort "Expected the older release to match after #{body.inspect}" unless
      status.success? && notes == "## Release 1.2.2\n\n- Older fix\n"
  end

  (1..3).each do |spaces|
    indent = ' ' * spaces
    body = "    ## Code example\n\n10. Shipped\n"
    File.write(changelog, "# Changelog\n\n- Introduction\n\n> - Example\n\n#{indent}#{heading}\n\n#{body}\n#{indent}#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected the release to match with indentation width #{spaces}" unless
      status.success? && notes == "## Release 1.2.3\n\n#{body}"
  end

  policy = "# Maintenance policy\n\n- Unrelated text\n"
  subsection = "### Fixed\n\n- Shipped\n"
  File.write(changelog, "#{heading}\n\n#{subsection}\n#{policy}\n#{next_release}")
  notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
  abort 'Expected notes to include the subsection and stop at the level-one heading' unless
    status.success? && notes == "## Release 1.2.3\n\n#{subsection}"

  %w[=== --- -].each do |underline|
    setext = "Maintenance policy\n#{underline}\n\n- Unrelated text\n"
    File.write(changelog, "#{heading}\n\n#{setext}\n#{next_release}")
    notes, error, status = Open3.capture3('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected an empty release before #{underline} to fail without writing notes" unless
      !status.success? && notes.empty? && error.include?('1.2.3')

    File.write(changelog, "#{heading}\n\n#{subsection}\n#{setext}\n#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected notes to stop before the heading underlined with #{underline}" unless
      status.success? && notes == "## Release 1.2.3\n\n#{subsection}"

    body = "See the [migration guide][guide].\n\n#{definition}\n[more]:\n  /more\n  \"More\"\n"
    File.write(changelog, "#{heading}\n\n#{body}#{setext}\n#{next_release}")
    notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected reference definitions immediately before #{underline} to stay in the notes" unless
      status.success? && notes == "## Release 1.2.3\n\n#{body}"
  end

  tab_release = "##\t[1.2.2](url)\n- Older\n"
  File.write(changelog, "#{heading}\n\n- Shipped\n\n#{tab_release}")
  notes, status = Open3.capture2('ruby', notes_script, '1.2.3', chdir: dir)
  abort 'Expected notes to stop at a tab-separated heading' unless
    status.success? && notes == "## Release 1.2.3\n\n- Shipped\n"
  notes, status = Open3.capture2('ruby', notes_script, '1.2.2', chdir: dir)
  abort 'Expected a tab-separated release to match directly' unless
    status.success? && notes == "## Release 1.2.2\n\n- Older\n"

  {
    'reference definition only' => "#{heading}\n\n#{definition}\n",
    'multiple reference definitions' => "#{heading}\n#{definition}\n   [more]: <docs/more> 'More'\n",
    'definitions and comments' => "#{heading}\n<!-- Draft\n-->\n#{definition}\n<!-- TODO -->\n",
    'multiline definition' => "#{heading}\n[guide]:\n  /guide\n  \"Migration guide\"\n",
    'single-line comment only' => "#{heading}\n\n<!-- TODO -->\n",
    'multiline comment only' => "#{heading}\n\n<!--\n- Draft\n-->\n",
    'multiple comments only' => "#{heading}\n \t<!-- One --> <!-- Two\n-->\n\n<!-- Three -->",
    'comment starting in the heading' => "#{heading} <!--\n- Draft\n-->\n",
    'empty section before a level-one heading' => "#{heading}\n\n#{policy}",
    'level-one release heading' => "# [1.2.3](url)\n\n- Shipped",
    'empty section before a tab-separated release' => "#{heading}\n\n#{tab_release}",
    'empty section before an indented release' => "#{heading}\n\n  #{next_release}",
    'four-space code indentation' => "    #{heading}\n\n- Example",
    'heading inside a fence' => "```markdown\n#{heading}\nExample\n```\n",
    'commented release' => "<!--\n#{heading}\n- Draft\n-->\n",
    'empty destination' => "## [1.2.3]()\n\n- Shipped",
    'blank destination' => "## [1.2.3]( )\n\n- Shipped",
    'unfinished link' => "## [1.2.3](\n\n- Shipped",
    'missing closing parenthesis' => "## [1.2.3](https://example.com/release\n\n- Shipped (today)",
    'duplicate sections' => "#{heading}\n\n- First\n\n#{heading}\n\n- Second",
    'malformed duplicate' => "#{heading}\n\n- First\n\n## [1.2.3]()\n\n- Second",
    'empty section' => "#{heading}\n  \n"
  }.each do |failure, content|
    File.write(changelog, "#{content}\n#{next_release}")
    notes, error, status = Open3.capture3('ruby', notes_script, '1.2.3', chdir: dir)
    abort "Expected #{failure} to fail without writing notes" unless
      !status.success? && notes.empty? && error.include?('1.2.3')
  end
end
