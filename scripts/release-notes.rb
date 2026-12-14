version = ARGV.fetch(0)
changelog = File.read(File.expand_path('../CHANGELOG.md', __dir__))
heading = /^## \[#{Regexp.escape(version)}\]\(/
sections = changelog.split(/(?=^## )/).select { |section| section.match?(heading) }
notes = sections.first.to_s.lines.drop(1).join.strip

abort "Expected one nonempty changelog section for #{version}" unless sections.one? && !notes.empty?

puts "## Release #{version}", '', notes
