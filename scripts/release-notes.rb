version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
prefix = "## [#{version}]("
sections = changelog.split(/(?=^## )/).select { |section| section.start_with?(prefix) }
heading, *body = sections.first.to_s.lines
notes = body.join.strip

unless sections.one? && heading.delete_prefix(prefix).match?(/\A[^\s()]+\)/) && !notes.empty?
  abort "Expected one nonempty changelog section for #{version}"
end

puts "## Release #{version}", '', notes
