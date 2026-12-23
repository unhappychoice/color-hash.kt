LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
SECTION_BOUNDARY = /\A {0,3}[#]{1,2}(?=[ \t]|\r?$)/
PRE_OPEN = /\A {0,3}<pre(?=[\s>]|\z)/i
PRE_CLOSE = %r{</pre\s*>}i
INDENTED_CODE = /\A(?: {4}| {0,3}\t)/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
SETEXT_UNDERLINE = /\A {0,3}(?:=+|-+)[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(
  /\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, SETEXT_UNDERLINE, FENCE, PRE_OPEN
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

def markdown_blocks(changelog)
  Enumerator.new do |blocks|
    lists = [[]]
    depth = 0
    standalone = true
    pending = nil
    changelog.each_line do |line|
      if block_given? && yield
        blocks << [line, false, false]
        next
      end

      # A boundary can reveal an inline comment in the preceding paragraph.
      candidate = pending ? lists.map(&:dup) : lists
      boundary, pre, in_list, next_depth, standalone = markdown_line(line, candidate, depth, standalone)
      if boundary && pending
        blocks << pending
        pending = nil
        if block_given? && yield
          blocks << [line, false, false]
          standalone = true
          next
        end
      end
      lists = candidate
      depth = next_depth
      pending ||= [+'', pre, in_list]
      pending.first << line
      if standalone
        blocks << pending
        pending = nil
      end
    end
    blocks << pending if pending
  end.lazy
end

def markdown_line(line, lists, depth, standalone)
  text, quotes = quote_content(expand_tabs(line), lists)
  items = lists[quotes]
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
  item = list_item(text, parent_indent, new_block)
  starts_item = starts_item?(items, item, level, new_block)
  content = item.post_match if starts_item
  pre = quotes.zero? && content.match?(PRE_OPEN)
  standalone ||= pre
  boundary = starts_item || new_block || standalone
  if boundary
    lists.slice!((quotes + 1)..)
    depth = quotes
  end
  [boundary, pre, level.positive?, depth, standalone]
end

def expand_tabs(line)
  return line unless line.include?("\t")

  line.split("\t", -1).reduce { |text, part| text << ' ' * (4 - text.length % 4) << part }
end

def quote_content(line, lists)
  quotes = 0
  offset = 0
  while (marker = QUOTE_MARKER.match(line, offset))
    lists[quotes].reject! { |entry| entry.end(0) > marker[1].length }
    quotes += 1
    lists[quotes] ||= []
    offset = marker.end(0)
  end
  [line[offset..], quotes]
end

def list_item(text, parent_indent, new_block)
  return if text[parent_indent..].match?(THEMATIC_BREAK)

  # An empty marker has one column of implicit padding.
  item = LIST_ITEM.match(text.chomp + ' ', parent_indent)
  return if !new_block && item && item.post_match.strip.empty?

  item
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
  in_pre = false
  in_comment = false
  markdown_blocks(changelog) { closing_fence || in_pre || in_comment }.slice_before do |block, pre, in_list|
    if closing_fence
      closing_fence = nil if block.chomp.match?(closing_fence)
      next false
    end

    if in_pre || (!in_comment && pre)
      closing = PRE_CLOSE.match(block)
      in_pre = closing.nil?
      in_comment, = scan_comments(closing.post_match, false) if closing
      next false
    end

    next false if !in_comment && block.match?(INDENTED_CODE)

    if !in_comment && (fence = block[FENCE, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

    heading = !in_comment && !in_list && block.match?(SECTION_BOUNDARY)
    in_comment, = scan_comments(block, in_comment)
    heading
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
