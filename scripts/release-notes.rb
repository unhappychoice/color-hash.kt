LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
SECTION_BOUNDARY = /\A {0,3}[#]{1,2}(?=[ \t]|\r?$)/
RAW_HTML_OPEN = /\A {0,3}<(pre|textarea)(?=[\s>]|\z)/i
INDENTED_CODE = /\A(?: {4}| {0,3}\t)/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
SETEXT_UNDERLINE = /\A {0,3}(?:=+|-+)[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(
  /\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, SETEXT_UNDERLINE, FENCE, RAW_HTML_OPEN
)
QUOTE_PREFIX = /\A(?: {0,3}>[ \t]?)*/
# With five or more spaces, only the first separates the marker from indented code.
LIST_ITEM = /\G {0,3}(?:[-+*]|(?<number>\d{1,9})(?<delimiter>[.)]))(?:[ \t]{1,4}(?![ \t])|[ \t])/
CODE_SPAN_OR_COMMENT = /\\[\\`<]|(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/m

LINK_TITLE = /(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^()\\])*\))/
LINK_REFERENCE = /
  \G^[ ]{0,3}\[((?!\s*\])(?:\\.|[^\[\]\\])+)\]:
  [ \t]*(?:\r?\n[ \t]*)?
  (?:<(?:\\.|[^<>\\\r\n])*>|[^\s<]\S*)
  (?:
    (?:[ \t]+|[ \t]*\r?\n[ \t]*)
    #{LINK_TITLE}
  )?
  [ \t]*(?:\r?\n|\z)
/x
MARKDOWN_TOKEN = Regexp.union(CODE_SPAN_OR_COMMENT, LINK_REFERENCE)

REFERENCE_LINK = /
  \\. | \[(?<caption>(?:\\.|[^\[\]\\])*)\]
  (?:
    (?<inline>
      \(\s*
      (?: <(?:\\.|[^<>\\\r\n])*> | (?<destination>(?:\\.|[^\s()\\]|\(\g<destination>\))*) )
      (?:\s+#{LINK_TITLE})?\s*\)
    )
    | \[(?<label>(?:\\.|[^\[\]\\])*)\]
    | (?!\[)
  )
/x
MarkdownLine = Struct.new(:source, :boundary, :content, :tag, :depth, :indent)
ReleaseSection = Struct.new(:blocks, :definitions, :references)

def reference_label(label)
  label.strip.gsub(/\s+/, ' ').downcase(:fold)
end

def markdown_blocks(changelog)
  items = []
  depth = 0
  standalone = true
  changelog.each_line.lazy.map do |line|
    prefix = items.any? && line.start_with?(' ' * items.first.end(0)) ? '' : line[QUOTE_PREFIX]
    text = line[prefix.length..]
    quotes = prefix.count('>')
    items.clear if quotes > depth
    new_block = standalone || quotes > depth
    indent = text[/\A */].length
    level = items.count { |entry| entry.end(0) <= indent }
    parent_indent = level.zero? ? 0 : items[level - 1].end(0)
    content = text[parent_indent..]
    standalone = content.match?(STANDALONE_LINE)
    standalone ||= new_block && line.match?(INDENTED_CODE)
    if (new_block || standalone) && text.match?(/\S/)
      items.slice!(level..)
    end
    item = LIST_ITEM.match(text, parent_indent)
    starts_item = starts_item?(items, item, level, new_block)
    if starts_item
      parent_indent = item.end(0)
      content = text[parent_indent..]
    end
    if parent_indent.positive?
      inner_prefix = content[QUOTE_PREFIX]
      quotes += inner_prefix.count('>')
      content = content[inner_prefix.length..]
      new_block ||= quotes > depth
      standalone ||= content.match?(FENCE)
    end
    tag = content[RAW_HTML_OPEN, 1] if quotes.zero?
    standalone ||= !tag.nil?
    boundary = starts_item || new_block || standalone
    depth = quotes if boundary
    MarkdownLine.new(line, boundary, content, tag, quotes, parent_indent)
  end.slice_before(&:boundary).map do |lines|
    first = lines.first
    [lines.map(&:source).join, lines.map(&:content).join, first.tag, first.depth, first.indent]
  end
end

def starts_item?(items, item, level, new_block)
  return false unless item
  if item[:number] && item[:number].to_i != 1 && !new_block
    return false unless items[level]&.[](:delimiter) == item[:delimiter]
  end

  items[level..] = [item]
  true
end

def release_sections(changelog)
  closing_fence = nil
  fence_depth = fence_indent = 0
  closing_tag = nil
  in_comment = false
  sections = []
  markdown_blocks(changelog).each do |block, content, tag, depth, indent|
    if closing_fence && (depth < fence_depth || (indent < fence_indent && block.match?(/\S/)))
      closing_fence = nil
    end
    heading = !closing_fence && !closing_tag && !in_comment && block.match?(SECTION_BOUNDARY)
    sections << ReleaseSection.new([], {}, []) if heading || sections.empty?
    section = sections.last
    section.blocks << block
    if closing_fence
      closing_fence = nil if depth == fence_depth && indent == fence_indent && content.chomp.match?(closing_fence)
      next
    end

    closing_tag ||= %r{</#{tag}\s*>}i if tag && !in_comment
    if closing_tag
      if (closing = closing_tag.match(block))
        closing_tag = nil
        in_comment, = scan_comments(closing.post_match, false)
      end
      next
    end

    next if !in_comment && content.match?(INDENTED_CODE)

    if !in_comment && (fence = content[FENCE, 1])
      fence_depth, fence_indent = depth, indent
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next
    end

    in_comment, = scan_comments(content, in_comment, heading ? nil : section)
  end
  sections
end

def collect_references(section, visible, block)
  visible.scan(REFERENCE_LINK) do
    link = Regexp.last_match
    next if link[:inline] || !link[:caption]

    key = link[:label].to_s.empty? ? :caption : :label
    section.references << reference_label(block[link.begin(key)...link.end(key)])
  end
end

def scan_comments(block, in_comment, section = nil)
  offset = 0
  # Mask literal brackets without changing the offsets of reference labels.
  visible = block.dup
  while (token = (in_comment ? /-->[ \t]*(?:\r?\n)?/ : MARKDOWN_TOKEN).match(block, offset))
    if token[1]
      visible[token.begin(0)...token.end(0)] = '`' * token[0].length
    elsif !token[0].start_with?('\\')
      start = in_comment ? offset : token.begin(0)
      visible[start...token.end(0)] = ' ' * (token.end(0) - start)
      section.definitions[reference_label(token[2])] ||= token[0].chomp if section && token[2]
    end
    in_comment = token[0] == '<!--'
    offset = token.end(0)
  end
  visible.slice!(offset..) if in_comment
  collect_references(section, visible, block) if section
  [in_comment, visible.match?(/\S/)]
end

def release_body(section, prefix)
  heading, *lines = section.blocks
  return unless heading.match?(/#{prefix}[^\s()]+\)/)

  in_comment, = scan_comments(heading, false)
  body = lines.join
  in_comment ? body.partition('-->').last : body
end

def shared_definitions(release, sections)
  before = []
  after = []
  release.references.uniq.each do |label|
    first = sections.lazy.map { |section| section.definitions[label] }.find(&:itself)
    local = release.definitions[label]
    next if first == local

    # Markdown uses the first definition, so a conflicting local one must come second.
    (local ? before : after) << first
  end
  [before, after]
end

def release_content?(body)
  in_comment = false
  markdown_blocks(body).any? do |_, block|
    in_comment, content = scan_comments(block, in_comment)
    content
  end
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = /#{LEVEL_TWO_HEADING}\[#{Regexp.escape(version)}\]\(/
changelog_sections = release_sections(changelog)
sections = changelog_sections.select { |section| section.blocks.first.match?(prefix) }
body = release_body(sections.first, prefix) if sections.one?

unless body && release_content?(body)
  abort "Expected one nonempty changelog section for #{version}"
end

lines = body.lines
lines.shift while lines.first.match?(/\A\s*\z/)
lines.pop while lines.last.match?(/\A\s*\z/)
before, after = shared_definitions(sections.first, changelog_sections)
puts "## Release #{version}", ''
puts before.join("\n"), '' unless before.empty?
puts lines.join
puts '', after.join("\n") unless after.empty?
