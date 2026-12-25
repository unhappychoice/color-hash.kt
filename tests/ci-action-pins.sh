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

def resolve_aliases(node, anchors = {})
  return anchors.fetch(node.anchor) if node.alias?

  anchors[node.anchor] = node if node.anchor
  node.children&.map! { |child| resolve_aliases(child, anchors) }
  node
end

def each_entry(node, name = nil)
  return unless node.mapping?

  node.children.each_slice(2) do |key, value|
    yield key, value if key.scalar? && (name.nil? || key.value == name)
  end
end

def each_reference(workflow, &check)
  each_entry(workflow, 'jobs') do |_, jobs|
    each_entry(jobs) do |_, job|
      each_entry(job, 'uses', &check)
      each_entry(job, 'steps') do |_, steps|
        next unless steps.sequence?

        steps.children.each { |step| each_entry(step, 'uses', &check) }
      end
    end
  end
end

count = 0
failed = false
ARGV.each do |path|
  source = File.read(path)
  lines = source.lines
  YAML.parse_stream(source, filename: path) do |document|
    each_reference(resolve_aliases(document.root)) do |key, value|
      count += 1
      next if pinned?(value, lines)

      action = value.scalar? ? value.value.inspect : 'uses'
      puts "#{path}:#{key.start_line + 1}: Expected a full commit SHA and release comment for #{action}."
      failed = true
    end
  end
end
puts "#{ARGV.last}: Expected at least one uses entry." if count.zero?
exit 1 if failed || count.zero?
RUBY
