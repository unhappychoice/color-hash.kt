#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
set --
for workflow in .github/workflows/*.yml .github/workflows/*.yaml; do
    if [ -f "$workflow" ]; then
        set -- "$@" "$workflow"
    fi
done
if [ "$#" -eq 0 ]; then
    echo "Expected at least one workflow in .github/workflows." >&2
    exit 1
fi

ruby -ryaml - "$@" <<'RUBY'
def pinned?(value, lines)
  return false unless value.scalar? && value.start_line == value.end_line
  return false unless value.value.match?(/\A[^\s@]+@[0-9a-f]{40}\z/)

  # YAML omits comments, so check the source after the scalar and any flow delimiters.
  suffix = lines.fetch(value.end_line)[value.end_column..]
  suffix.match?(/\A(?:[ \t]*[}\]])*\s+# v\d+\.\d+\.\d+\s*\z/)
end

count = 0
failed = false
ARGV.each do |path|
  source = File.read(path)
  lines = source.lines
  YAML.parse_stream(source, filename: path).each do |node|
    next unless node.mapping?

    node.children.each_slice(2) do |key, value|
      next unless key.scalar? && key.value == 'uses'

      count += 1
      next if pinned?(value, lines)

      puts "#{path}:#{key.start_line + 1}: Expected a full commit SHA and release comment."
      failed = true
    end
  end
end
puts "#{ARGV.last}: Expected at least one uses entry." if count.zero?
exit 1 if failed || count.zero?
RUBY
