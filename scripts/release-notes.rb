LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
SETEXT_UNDERLINE = /\A {0,3}(?:=+|-+)[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(
  /\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, SETEXT_UNDERLINE, FENCE
)
QUOTE_PREFIX = /\A(?: {0,3}>[ \t]?)*/
LIST_ITEM = /\A(?<spaces> *)(?:[-+*]|(?<number>\d{1,9})(?<delimiter>[.)]))[ \t]+/
CODE_SPAN_OR_COMMENT = /\\[\\`]|(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/m

def markdown_blocks(changelog)
  items = []
  depth = 0
  standalone = true
  changelog.each_line.slice_before do |line|
    text = line.sub(QUOTE_PREFIX, '')
    quotes = line[QUOTE_PREFIX].count('>')
    items.clear if quotes > depth
    new_block = standalone || quotes > depth
    standalone = text.match?(STANDALONE_LINE)
    if (new_block || standalone) && text.match?(/\S/)
      indent = text[/\A */].length
      items.pop while items.any? && items.last.end(0) > indent
    end
    boundary = starts_item?(items, text, new_block) || new_block || standalone
    depth = quotes if boundary
    boundary
  end.lazy.map(&:join)
end

def starts_item?(items, text, new_block)
  item = LIST_ITEM.match(text)
  return false unless item
  indent = item[:spaces].length
  level = items.count { |entry| entry.end(0) <= indent }
  parent_indent = level.zero? ? 0 : items[level - 1].end(0)
  return false if indent > parent_indent + 3
  if item[:number] && item[:number].to_i != 1 && !new_block
    return false unless items[level]&.[](:delimiter) == item[:delimiter]
  end

  items[level..] = [item]
  true
end

def release_sections(changelog)
  closing_fence = nil
  in_comment = false
  markdown_blocks(changelog).slice_before do |block|
    if closing_fence
      closing_fence = nil if block.chomp.match?(closing_fence)
      next false
    end

    if !in_comment && (fence = block[FENCE, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

    heading = !in_comment && block.match?(LEVEL_TWO_HEADING)
    in_comment, = scan_comments(block, in_comment)
    heading
  end
end

def scan_comments(block, in_comment)
  offset = 0
  content = false
  while (token = (in_comment ? /-->/ : CODE_SPAN_OR_COMMENT).match(block, offset))
    unless in_comment
      content ||= token[0] != '<!--' || block[offset...token.begin(0)].match?(/\S/)
    end
    in_comment = token[0] == '<!--'
    offset = token.end(0)
  end
  content ||= block.match?(/\S/, offset) unless in_comment
  [in_comment, content]
end

def release_content?(heading, body)
  in_comment, = scan_comments(heading, false)
  body.any? do |block|
    in_comment, content = scan_comments(block, in_comment)
    content
  end
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = /#{LEVEL_TWO_HEADING}\[#{Regexp.escape(version)}\]\(/
sections = release_sections(changelog).select { |section| section.first.match?(prefix) }
heading, *body = sections.first

unless sections.one? && heading.match?(/#{prefix}[^\s()]+\)/) && release_content?(heading, body)
  abort "Expected one nonempty changelog section for #{version}"
end

puts "## Release #{version}", '', body.join.strip
