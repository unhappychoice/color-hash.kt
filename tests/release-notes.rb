require 'open3'

root = File.expand_path('..', __dir__)
notes_script = 'scripts/release-notes.rb'
notes, status = Open3.capture2('ruby', notes_script, '0.2.0', chdir: root)
abort 'Expected notes for only the requested version' unless
  status.success? && notes.start_with?("## Release 0.2.0\n\n- Configured Maven publishing") &&
  !notes.include?('## [') && !notes.include?('Hue interpolation now divides')
notes, error, status = Open3.capture3('ruby', notes_script, '999.999.999', chdir: root)
abort 'Expected a missing version to fail without writing notes' unless
  !status.success? && notes.empty? && error.include?('999.999.999')
