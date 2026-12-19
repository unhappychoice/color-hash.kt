LEVEL_TWO_HEADING = /\A {0,3}## /

def release_sections(changelog)
  closing_fence = nil
  in_comment = false
  changelog.each_line.slice_before do |line|
    if closing_fence
      closing_fence = nil if line.chomp.match?(closing_fence)
      next false
    end

    if !in_comment && (fence = line[/\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
      next false
    end

    heading = !in_comment && line.match?(LEVEL_TWO_HEADING)
    line.scan(/<!--|-->/) { |marker| in_comment = marker == '<!--' }
    heading
  end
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
