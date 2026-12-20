LEVEL_TWO_HEADING = /\A {0,3}##[ \t]+/
CODE_SPAN_OR_COMMENT = /(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)|<!--/

def release_sections(changelog)
  closing_fence = nil
  in_comment = false
  changelog.each_line.slice_before do |line|
    if closing_fence
      closing_fence = nil if line.chomp.match?(closing_fence)
      next false
    end

    next false if !in_comment && line.match?(/\A(?: {4}| {0,3}\t)/)

    if !in_comment && (fence = line[/\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

    heading = !in_comment && line.match?(LEVEL_TWO_HEADING)
    in_comment = comment_open_after?(line, in_comment)
    heading
  end
end

def comment_open_after?(line, in_comment)
  offset = 0
  while (token = (in_comment ? /-->/ : CODE_SPAN_OR_COMMENT).match(line, offset))
    in_comment = token[0] == '<!--'
    offset = token.end(0)
  end
  in_comment
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = /#{LEVEL_TWO_HEADING}\[#{Regexp.escape(version)}\]\(/
sections = release_sections(changelog).select { |section| section.first.match?(prefix) }
heading, *body = sections.first
notes = body.join.strip

unless sections.one? && heading.match?(/#{prefix}[^\s()]+\)/) && !notes.empty?
  abort "Expected one nonempty changelog section for #{version}"
end

puts "## Release #{version}", '', notes
