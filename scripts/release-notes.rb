LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
SECTION_BOUNDARY = /\A {0,3}[#]{1,2}(?=[ \t]|\r?$)/
RAW_HTML_OPEN = /\A {0,3}<(pre|textarea|script|style|table)(?=[\s>]|\z)/i
INDENTED_CODE = /\A(?: {4}| {0,3}\t)/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
SETEXT_UNDERLINE = /\A {0,3}(?:=+|-+)[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(
  /\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, SETEXT_UNDERLINE, FENCE, RAW_HTML_OPEN
)
QUOTE_MARKER = /\G( {0,3})>[ \t]?/
LIST_ITEM = /\G {0,3}(?:[-+*]|(?<number>\d{1,9})(?<delimiter>[.)]))(?: {1,4}(?=\S)| )/
CODE_SPAN_OR_COMMENT = /\\[\\`<]|(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/m

LINK_REFERENCE = /
  ^[ ]{0,3}\[(?!\s*\])(?:\\.|[^\[\]\\])+\]:
  [ \t]*(?:\r?\n[ \t]*)?
  (?:<(?:\\.|[^<>\\\r\n])*>|[^\s<]\S*)
  (?:
    (?:[ \t]+|[ \t]*\r?\n[ \t]*)
    (?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^()\\])*\))
  )?
  [ \t]*\r?$
/x
MARKDOWN_TOKEN = Regexp.union(CODE_SPAN_OR_COMMENT, LINK_REFERENCE)

MarkdownBlock = Struct.new(:text, :tag, :nested, :fence, :setext, keyword_init: true)
ListItem = Struct.new(:indent, :delimiter, :empty)

def markdown_blocks(changelog)
  Enumerator.new do |blocks|
    lists = [[]]
    depth = 0
    standalone = true
    pending = nil
    closing_fence = nil
    changelog.each_line do |line|
      if closing_fence
        indent, pattern = closing_fence
        expanded = expand_tabs(line)
        if expanded.strip.empty? || expanded.start_with?(' ' * indent)
          closing_fence = nil if expanded[indent..]&.match?(pattern)
          blocks << MarkdownBlock.new(text: line, fence: true)
          next
        end
        closing_fence = nil
      end
      if block_given? && yield
        blocks << MarkdownBlock.new(text: line)
        next
      end

      # A boundary can reveal an inline comment in the preceding paragraph.
      candidate = pending ? lists.map(&:dup) : lists
      block, boundary, next_depth, standalone = markdown_line(line, candidate, depth, standalone)
      if boundary && pending
        emit_paragraph(blocks, pending, line)
        pending = nil
        if block_given? && yield
          blocks << MarkdownBlock.new(text: line)
          standalone = true
          next
        end
      end
      lists = candidate
      depth = next_depth
      if standalone
        closing_fence = block.fence
        blocks << block
      elsif pending
        pending.text << line
      else
        pending = block
      end
    end
    blocks << pending if pending
  end.lazy
end

def emit_paragraph(blocks, pending, following)
  return blocks << pending if pending.nested || !following.match?(SETEXT_UNDERLINE)

  definitions = pending.text.match(/\A(?:#{LINK_REFERENCE}\n)+/)
  if definitions
    blocks << MarkdownBlock.new(text: definitions[0])
    pending.text = definitions.post_match
  end
  pending.setext = true
  blocks << pending unless pending.text.empty?
end

def markdown_line(line, lists, depth, standalone)
  text, quotes = quote_content(expand_tabs(line), lists)
  items = lists[quotes]
  new_block = standalone || quotes > depth
  indent = text[/\A */].length
  level = items.count { |entry| entry.indent <= indent }
  parent_indent = level.zero? ? 0 : items[level - 1].indent
  content = text[parent_indent..]
  standalone = content.match?(STANDALONE_LINE)
  standalone ||= new_block && line.match?(INDENTED_CODE)
  item = list_item(text, parent_indent, new_block || items[level])
  update_items(items, level, text, new_block || standalone)
  starts_item = starts_item?(items, item, level, new_block)
  content = item.post_match if starts_item
  block = MarkdownBlock.new(text: line, nested: quotes.positive? || items.any?)
  if quotes.zero?
    block.tag = content[RAW_HTML_OPEN, 1]
    block.fence = fence_closer(content, starts_item ? item.end(0) : parent_indent)
  end
  standalone ||= !block.tag.nil? || !block.fence.nil?
  boundary = starts_item || new_block || standalone
  lists.slice!((quotes + 1)..) if boundary
  [block, boundary, boundary ? quotes : depth, standalone]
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

def fence_closer(content, indent)
  fence = content[FENCE, 1]
  [indent, /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\r?\n?\z/] if fence
end

def expand_tabs(line)
  return line unless line.include?("\t")

  line.split("\t", -1).reduce { |text, part| text << ' ' * (4 - text.length % 4) << part }
end

def quote_content(line, lists)
  quotes = 0
  offset = 0
  while (marker = QUOTE_MARKER.match(line, offset))
    lists[quotes].reject! { |entry| entry.indent > marker[1].length }
    quotes += 1
    lists[quotes] ||= []
    offset = marker.end(0)
  end
  [line[offset..], quotes]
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

def release_sections(changelog)
  closing_tag = nil
  in_comment = false
  markdown_blocks(changelog) { closing_tag || in_comment }.slice_before do |entry|
    next false if entry.fence

    block = entry.text
    tag = entry.tag

    closing_tag ||= %r{</#{tag}\s*>}i if tag && !in_comment
    if closing_tag
      if (closing = closing_tag.match(block))
        closing_tag = nil
        in_comment, = scan_comments(closing.post_match, false)
      end
      next false
    end

    next false if !in_comment && block.match?(INDENTED_CODE)

    visible = !in_comment && !entry.nested
    in_comment, content = scan_comments(block, in_comment)
    visible && (block.match?(SECTION_BOUNDARY) || (entry.setext && content && !in_comment))
  end.map { |section| section.map(&:text) }.eager
end

def scan_comments(block, in_comment)
  offset = 0
  content = false
  while (token = (in_comment ? /-->/ : MARKDOWN_TOKEN).match(block, offset))
    unless in_comment
      content ||= token[0].start_with?('`', '\\') || block[offset...token.begin(0)].match?(/\S/)
    end
    in_comment = token[0] == '<!--'
    offset = token.end(0)
  end
  content ||= block.match?(/\S/, offset) unless in_comment
  [in_comment, content]
end

def release_body(section, prefix)
  heading, *lines = section
  return unless heading.match?(/#{prefix}[^\s()]+\)/)

  in_comment, = scan_comments(heading, false)
  body = lines.join
  in_comment ? body.partition('-->').last : body
end

def release_content?(body)
  in_comment = false
  markdown_blocks(body).any? do |block|
    in_comment, content = scan_comments(block.text, in_comment)
    content
  end
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = /#{LEVEL_TWO_HEADING}\[#{Regexp.escape(version)}\]\(/
sections = release_sections(changelog).select { |section| section.first.match?(prefix) }
body = release_body(sections.first, prefix) if sections.one?

unless body && release_content?(body)
  abort "Expected one nonempty changelog section for #{version}"
end

lines = body.lines
lines.shift while lines.first.match?(/\A\s*\z/)
lines.pop while lines.last.match?(/\A\s*\z/)
puts "## Release #{version}", '', lines.join
