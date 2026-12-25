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
LIST_ITEM = /\G {0,3}(?:[-+*]|(?<number>\d{1,9})(?<delimiter>[.)]))[ \t]+/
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

def expand_tabs(line)
  line.gsub(/\G[^\t]*\t/) do |segment|
    prefix = segment.chop
    prefix + ' ' * (4 - prefix.length % 4)
  end
end

def append_fenced_lines(lines, block, fence, indent)
  closer = /\A {#{indent},#{indent + 3}}#{fence[0]}{#{fence.length},}[ \t]*\z/
  loop do
    expanded = expand_tabs(lines.peek)
    break unless expanded.start_with?(' ' * indent) || !expanded.match?(/\S/)

    block << lines.next
    break if expanded.chomp.match?(closer)
  end
end

def markdown_blocks(changelog, &allow_fence)
  enum_for(:each_markdown_block, changelog, allow_fence).lazy
end

def each_markdown_block(changelog, allow_fence)
  pending = nil
  paragraph = false
  items = []
  depth = 0
  standalone = true
  lines = changelog.each_line
  loop do
    line = lines.next
    expanded = expand_tabs(line)
    text = expanded.sub(QUOTE_PREFIX, '')
    quotes = expanded[QUOTE_PREFIX].count('>')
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
    content = text[item.end(0)..] if starts_item
    tag = content[RAW_HTML_OPEN, 1] if quotes.zero?
    fence = content[FENCE, 1] if quotes.zero?
    standalone ||= !tag.nil? || !fence.nil?
    unless starts_item || new_block || standalone
      pending.first << line
      next
    end

    depth = quotes
    yield pending + [paragraph && line.match?(SETEXT_UNDERLINE)] if pending
    paragraph = quotes.zero? && items.empty? && !standalone
    fenced = fence && allow_fence&.call
    append_fenced_lines(lines, line, fence, starts_item ? item.end(0) : parent_indent) if fenced
    pending = [line, tag, fenced]
  end
  yield pending if pending
end

def starts_item?(items, item, level, new_block)
  return false unless item
  if item[:number] && item[:number].to_i != 1 && !new_block
    return false unless items[level]&.[](:delimiter) == item[:delimiter]
  end

  items[level..] = [item]
  true
end

def release_blocks(changelog, &allow_fence)
  markdown_blocks(changelog, &allow_fence).flat_map do |block, tag, fenced, setext|
    definitions = block.match(/\A(?:#{LINK_REFERENCE}\n)+/) if setext
    if definitions && !definitions.post_match.empty?
      [[definitions[0], nil, false, false], [definitions.post_match, tag, fenced, true]]
    else
      [[block, tag, fenced, setext]]
    end
  end
end

def release_sections(changelog)
  closing_tag = nil
  in_comment = false
  blocks = release_blocks(changelog) { !in_comment && !closing_tag }
  blocks.slice_before do |block, tag, fence, setext|
    next false if fence

    closing_tag ||= %r{</#{tag}\s*>}i if tag && !in_comment
    if closing_tag
      if (closing = closing_tag.match(block))
        closing_tag = nil
        in_comment, = scan_comments(closing.post_match, false)
      end
      next false
    end

    next false if !in_comment && block.match?(INDENTED_CODE)

    visible = !in_comment
    in_comment, content = scan_comments(block, in_comment)
    visible && (block.match?(SECTION_BOUNDARY) || (setext && content && !in_comment))
  end.map { |section| section.map(&:first) }.eager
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
  markdown_blocks(body).any? do |block, _|
    in_comment, content = scan_comments(block, in_comment)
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
