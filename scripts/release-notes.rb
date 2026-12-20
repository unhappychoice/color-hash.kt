LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
FENCE = /\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/
THEMATIC_BREAK = /\A {0,3}(?<marker>[-*_])(?:[ \t]*\k<marker>){2,}[ \t]*\r?\n?\z/
STANDALONE_LINE = Regexp.union(/\A\s*\z/, /\A {0,3}[#]{1,6}(?:\s|\z)/, /\A {0,3}<!--/, THEMATIC_BREAK, FENCE)
QUOTE_PREFIX = /\A(?: {0,3}>[ \t]?)*/
LIST_ITEM = /#{QUOTE_PREFIX} {0,3}(?:[-+*]|\d+[.)])[ \t]+/
CODE_SPAN_OR_COMMENT = /(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/m

def markdown_blocks(changelog)
  depth = nil
  changelog.each_line.chunk_while do |line, following|
    depth ||= quote_depth(line)
    boundary = line.match?(STANDALONE_LINE) || following.match?(STANDALONE_LINE) ||
      following.match?(LIST_ITEM) || quote_depth(following) > depth
    depth = nil if boundary
    !boundary
  end.lazy.map(&:join)
end

def quote_depth(line)
  line[QUOTE_PREFIX].count('>')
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
      content ||= !token[1].nil? || block[offset...token.begin(0)].match?(/\S/)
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
