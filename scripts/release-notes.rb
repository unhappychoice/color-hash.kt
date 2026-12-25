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

def markdown_blocks(changelog)
  items = []
  depth = 0
  standalone = true
  changelog.each_line.lazy.map do |line|
    text = line.sub(QUOTE_PREFIX, '')
    quotes = line[QUOTE_PREFIX].count('>')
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
    standalone ||= !tag.nil?
    boundary = starts_item || new_block || standalone
    depth = quotes if boundary
    paragraph = quotes.zero? && items.empty? && !standalone
    [line, boundary, tag, paragraph]
  end.slice_before { |_, boundary, _| boundary }.map do |lines|
    [lines.map(&:first).join, *lines.first.drop(2)]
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

def release_blocks(changelog)
  markdown_blocks(changelog).chain([[]]).each_cons(2).flat_map do |(block, tag, paragraph), (following, *)|
    setext = paragraph && following&.match?(SETEXT_UNDERLINE)
    definitions = block.match(/\A(?:#{LINK_REFERENCE}\n)+/) if setext
    if definitions && !definitions.post_match.empty?
      [[definitions[0], nil, false], [definitions.post_match, tag, true]]
    else
      [[block, tag, setext]]
    end
  end
end

def release_sections(changelog)
  closing_fence = nil
  closing_tag = nil
  in_comment = false
  release_blocks(changelog).slice_before do |block, tag, setext|
    if closing_fence
      closing_fence = nil if block.chomp.match?(closing_fence)
      next false
    end

    closing_tag ||= %r{</#{tag}\s*>}i if tag && !in_comment
    if closing_tag
      if (closing = closing_tag.match(block))
        closing_tag = nil
        in_comment, = scan_comments(closing.post_match, false)
      end
      next false
    end

    next false if !in_comment && block.match?(INDENTED_CODE)

    if !in_comment && (fence = block[FENCE, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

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
