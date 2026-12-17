def release_sections(changelog)
  closing_fence = nil
  changelog.each_line.slice_before do |line|
    if closing_fence
      closing_fence = nil if line.chomp.match?(closing_fence)
      next false
    end

    if (fence = line[/\A {0,3}(`{3,}(?=[^`]*\z)|~{3,})/, 1])
      closing_fence = /\A {0,3}#{fence[0]}{#{fence.length},}[ \t]*\z/
    end
    line.start_with?('## ')
  end
end

version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = "## [#{version}]("
sections = release_sections(changelog).select { |section| section.first.start_with?(prefix) }
heading, *body = sections.first
notes = body.join.strip

unless sections.one? && heading.delete_prefix(prefix).match?(/\A[^\s()]+\)/) && !notes.empty?
  abort "Expected one nonempty changelog section for #{version}"
end

puts "## Release #{version}", '', notes
