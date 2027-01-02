LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
SECTION_BOUNDARY = /\A {0,3}[#]{1,2}(?=[ \t]|\r?$)/
RAW_HTML_OPEN = /\A {0,3}<(pre|textarea|script|style|table)(?=[\s>]|\z)/i
CDATA_OPEN = /\A {0,3}<!\[CDATA\[/
PROCESSING_INSTRUCTION_OPEN = /\A {0,3}<\?/
INDENTED_CODE = /\A(?: {4}| {0,3}\t)/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
SETEXT_UNDERLINE = /\A {0,3}(?:=+|-+)[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(
  /\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, SETEXT_UNDERLINE, FENCE,
  RAW_HTML_OPEN, CDATA_OPEN, PROCESSING_INSTRUCTION_OPEN
)
QUOTE_MARKER = /\G {0,3}>[ \t]?/
LIST_ITEM = /\G {0,3}(?:[-+*]|(?<number>\d{1,9})(?<delimiter>[.)]))(?: {1,4}(?=\S)| )/
CODE_SPAN_OR_COMMENT = /\\[\\`<\[]|(?<!`)(?<ticks>`+)(?!`).*?(?<!`)\k<ticks>(?!`)|<!--/m
INLINE_HTML = %r{
  (?<html>
    <[a-z][a-z0-9+.-]{1,31}:[^\x00-\x20<>]*>
    | </?[a-z][a-z0-9-]*(?=\s|/?>)(?:[^"'><]|"[^"]*"|'[^']*')*>
  )
}ix

LINK_TITLE = /(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^()\\])*\))/

# Recursive groups need distinct names when both link forms share a regexp.
def link_destination(name)
  /
    <(?:\\.|[^<>\\\r\n])*>
    | (?!<)(?<#{name}>(?:\\[()\\]|[^\x00-\x20\x7f()\\]|\\(?![()\\])|\(\g<#{name}>\))*)
  /x
end

LINK_REFERENCE = /
  \G^[ ]{0,3}\[(?<label>(?!\s*\])(?:\\.|[^\[\]\\])+)\]:
  [ \t]*(?:\r?\n[ \t]*)?
  (?=\S)(?:#{link_destination(:reference_destination)})
  (?:
    (?:[ \t]+|[ \t]*\r?\n[ \t]*)
    #{LINK_TITLE}
  )?
  [ \t]*(?:\r?\n|\z)
/x
LINK_CAPTION = /\[(?<caption>(?:\\.|[^\[\]\\])*)\]/
INLINE_TARGET = /
  (?<inline>
    \(\s*
    (?:#{link_destination(:inline_destination)})
    (?:\s+#{LINK_TITLE})?\s*\)
  )
/x
MARKDOWN_TOKEN = Regexp.union(CODE_SPAN_OR_COMMENT, LINK_REFERENCE, INLINE_HTML, /#{LINK_CAPTION}#{INLINE_TARGET}/)

REFERENCE_LINK = /
  \\. | #{LINK_CAPTION}
  (?:
    #{INLINE_TARGET}
    | \[(?<label>(?:\\.|[^\[\]\\])*)\]
    | (?!\[)
  )
/x
ReleaseSection = Struct.new(:blocks, :definitions, :references, :unfinished)

def reference_label(label)
  label.strip.gsub(/\s+/, ' ').downcase(:fold)
end

MarkdownBlock = Struct.new(:text, :content, :html_end, :nested, :fence, :open_fence, :setext, keyword_init: true)
ListItem = Struct.new(:indent, :delimiter, :empty)

def markdown_blocks(changelog)
  Enumerator.new do |blocks|
    lists = [[]]
    depth = 0
    standalone = true
    pending = nil
    closing_fence = nil
    lines = changelog.lines
    lines.each_with_index do |line, index|
      if closing_fence
        prefix, pattern = closing_fence
        expanded = expand_tabs(line)
        if (container = prefix.match(expanded))
          closing_fence = nil if container.post_match.match?(pattern)
          blocks << MarkdownBlock.new(text: line, fence: true, open_fence: closing_fence)
          next
        end
        closing_fence = nil
      end
      if block_given? && yield(line, lists.first, lines[index + 1])
        blocks << MarkdownBlock.new(text: line)
        next
      end

      # A boundary can reveal an inline comment in the preceding paragraph.
      candidate = pending ? lists.map(&:dup) : lists
      block, boundary, next_depth, standalone = markdown_line(line, candidate, depth, standalone)
      if boundary && pending
        pending.setext = !pending.nested && line.match?(SETEXT_UNDERLINE)
        blocks << pending
        pending = nil
        if block_given? && yield(line, lists.first, lines[index + 1])
          blocks << MarkdownBlock.new(text: line)
          standalone = true
          next
        end
      end
      lists = candidate
      depth = next_depth
      if standalone
        closing_fence = block.open_fence
        blocks << block
      elsif pending
        pending.text << line
        pending.content << block.content
      else
        pending = block
      end
    end
    blocks << pending if pending
  end.lazy
end

def markdown_line(line, lists, depth, standalone)
  text = expand_tabs(line)
  quotes = 0
  prefix = +''
  items = offset = new_block = nil
  starts_item = false
  loop do
    items = lists[quotes] ||= []
    new_block = standalone || quotes > depth
    offset, started = list_content_offset(text, items, new_block)
    starts_item ||= started
    marker = QUOTE_MARKER.match(text, offset)
    break unless marker

    # Fence continuation lines repeat quote markers but replace list markers with spaces.
    prefix << " {#{offset}} {0,3}> ?+"
    text = marker.post_match
    quotes += 1
  end
  content = text[offset..]
  block = MarkdownBlock.new(text: line, content: content, nested: quotes.positive? || items.any?)
  block.html_end = html_block_end(content) if quotes.zero?
  block.open_fence = fence_closer(content, prefix, offset)
  block.fence = !!block.open_fence
  standalone = content.match?(STANDALONE_LINE) || (new_block && content.match?(INDENTED_CODE))
  boundary = starts_item || new_block || standalone
  lists.slice!((quotes + 1)..) if boundary
  [block, boundary, boundary ? quotes : depth, standalone]
end

def list_content_offset(text, items, new_block)
  indent = text[/\A */].length
  level = items.count { |entry| entry.indent <= indent }
  offset = level.zero? ? 0 : items[level - 1].indent
  boundary = new_block || text[offset..].match?(STANDALONE_LINE) || QUOTE_MARKER.match?(text, offset)
  item = list_item(text, offset, new_block || items[level])
  update_items(items, level, text, boundary)
  starts_item = false
  while starts_item?(items, item, level, new_block)
    starts_item = true
    offset = [item.end(0), text.length].min
    level += 1
    item = list_item(text, offset, true)
    new_block = true
  end
  [offset, starts_item]
end

def update_items(items, level, text, boundary)
  if text.strip.empty?
    items.pop if items.last&.empty
  else
    items.slice!(level..) if boundary
    return if level.zero? || !items[level - 1].empty

    parent = items[level - 1]
    items[level - 1] = ListItem.new(parent.indent, parent.delimiter, false)
  end
end

def html_block_end(content)
  return /\]\]>/ if content.match?(CDATA_OPEN)
  return /\?>/ if content.match?(PROCESSING_INSTRUCTION_OPEN)

  tag = content[RAW_HTML_OPEN, 1]
  %r{</#{tag}\s*>}i if tag
end

def fence_closer(content, prefix, indent)
  fence = content[FENCE, 1]
  [/\A#{prefix}(?: {#{indent}}|(?=\s*\z))/, /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\r?\n?\z/] if fence
end

def expand_tabs(line)
  return line unless line.include?("\t")

  line.split("\t", -1).reduce { |text, part| text << ' ' * (4 - text.length % 4) << part }
end

def list_item(text, parent_indent, allow_empty)
  return if text[parent_indent..].match?(THEMATIC_BREAK)

  # An empty marker has one column of implicit padding.
  item = LIST_ITEM.match(text.chomp + ' ', parent_indent)
  return if !allow_empty && item && item.post_match.strip.empty?

  item
end

def starts_item?(items, item, level, new_block)
  return false unless item
  if item[:number] && item[:number].to_i != 1 && !new_block
    return false unless items[level]&.delimiter == item[:delimiter]
  end

  items[level..] = [ListItem.new(item.end(0), item[:delimiter], item.post_match.strip.empty?)]
  true
end

def setext_heading(block, section)
  offset = 0
  while (definition = LINK_REFERENCE.match(block, offset))
    offset = definition.end(0)
  end
  title = block[offset..]
  in_comment, visible = scan_comments(title, false)
  return unless visible && !in_comment

  if offset.positive?
    definitions = block[...offset]
    section.blocks << definitions
    scan_comments(definitions, false, section)
  end
  title
end

def html_continuation?(line, items, following, html_end)
  return true if items.empty?

  padding = ' ' * items.last.indent
  text = expand_tabs(line)
  return true if text.strip.empty? || text.start_with?(padding)

  return false unless following && expand_tabs(following).start_with?(padding) && following.match?(html_end)

  # Only plain sample text can remain literal before the closing tag.
  parent_indent = items[-2]&.indent || 0
  return false unless text.start_with?(' ' * parent_indent)

  item = LIST_ITEM.match(text, parent_indent)
  return false unless item

  content = item.post_match
  !content.match?(STANDALONE_LINE) && !content.match?(REFERENCE_LINK) && !content.match?(LIST_ITEM)
end

def release_sections(changelog)
  html_end = nil
  in_comment = false
  sections = [ReleaseSection.new([], {}, [])]
  blocks = markdown_blocks(changelog) do |line, items, following|
    html_end = nil if html_end && !html_continuation?(line, items, following, html_end)
    html_end || in_comment
  end
  blocks.each do |entry|
    block = entry.text
    content = entry.content || block
    visible = !entry.nested && !entry.fence && !html_end && !in_comment
    title = visible && entry.setext && setext_heading(block, sections.last)
    heading = visible && (block.match?(SECTION_BOUNDARY) || title)
    block = content = title if title
    sections << ReleaseSection.new([], {}, []) if heading && sections.last.blocks.any?
    section = sections.last
    section.blocks << block
    section.unfinished = entry.open_fence
    next if entry.fence

    html_end ||= entry.html_end unless in_comment
    if html_end
      if (closing = html_end.match(block))
        html_end = nil
        in_comment, = scan_comments(closing.post_match, false)
      end
      next
    end

    next if !in_comment && content.match?(INDENTED_CODE)

    in_comment, = scan_comments(content, in_comment, heading ? nil : section)
  end
  sections.last.unfinished ||= html_end || in_comment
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
    if !in_comment && (token[:ticks] || token[:html])
      visible[token.begin(0)...token.end(0)] = '`' * token[0].length
    elsif in_comment || (!token[:inline] && !token[0].start_with?('\\'))
      start = in_comment ? offset : token.begin(0)
      visible[start...token.end(0)] = ' ' * (token.end(0) - start)
      section.definitions[reference_label(token[:label])] ||= token[0].chomp if section && !in_comment && token[:label]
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
    prepend = local || release.unfinished
    (prepend ? before : after) << first
  end
  [before, after]
end

def release_content?(body)
  in_comment = false
  markdown_blocks(body) { in_comment }.any? do |entry|
    block = entry.content || entry.text
    in_comment, content = scan_comments(block, in_comment)
    content
  end
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = /#{LEVEL_TWO_HEADING}\[#{Regexp.escape(version)}\]\(/
changelog_sections = release_sections(changelog)
sections = changelog_sections.select { |section| section.blocks.first&.match?(prefix) }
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
