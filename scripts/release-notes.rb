LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
SECTION_BOUNDARY = /\A {0,3}[#]{1,2}(?=[ \t]|\r?$)/
PRE_OPEN = /\A {0,3}<pre(?=[\s>]|\z)/i
PRE_CLOSE = %r{</pre\s*>}i
CODE_SPAN_OR_COMMENT = /(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/

def release_sections(changelog)
  block_end = nil
  in_comment = false
  changelog.each_line.slice_before do |line|
    if block_end
      block_end = nil if line.chomp.match?(block_end)
      next false
    end

    if !in_comment && line.match?(PRE_OPEN)
      block_end = PRE_CLOSE unless line.match?(PRE_CLOSE)
      next false
    end

    next false if !in_comment && line.match?(/\A(?: {4}| {0,3}\t)/)

    if !in_comment && (fence = line[/\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/, 1])
      block_end = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

    heading = !in_comment && line.match?(SECTION_BOUNDARY)
    in_comment, = scan_comments(line, in_comment)
    heading
  end
end

def scan_comments(line, in_comment)
  offset = 0
  content = false
  while (token = (in_comment ? /-->/ : CODE_SPAN_OR_COMMENT).match(line, offset))
    unless in_comment
      content ||= !token[1].nil? || line[offset...token.begin(0)].match?(/\S/)
    end
    in_comment = token[0] == '<!--'
    offset = token.end(0)
  end
  content ||= line.match?(/\S/, offset) unless in_comment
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
  body.each_line.any? do |line|
    in_comment, content = scan_comments(line, in_comment)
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

puts "## Release #{version}", '', body.strip
