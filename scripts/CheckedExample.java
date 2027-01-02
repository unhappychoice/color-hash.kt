import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.regex.Pattern;

public class CheckedExample {
    private static final Pattern LIST_ITEM = Pattern.compile(" {0,3}(?:[-+*]|[0-9]{1,9}[.)]) {1,4}(?! )");
    private static final Pattern FENCE = Pattern.compile(" {0,3}(`{3,}|~{3,})(.*)");
    private static final Pattern PRE_OPEN = Pattern.compile(" {0,3}<pre(?:[ \t>]|$)", Pattern.CASE_INSENSITIVE);
    private static final Pattern PRE_CLOSE = Pattern.compile("</pre>", Pattern.CASE_INSENSITIVE);

    public static void main(String[] args) throws IOException {
        String id = args[0];
        Path file = Path.of(args[1]);
        try {
            String language = args.length > 2 ? args[2] : "kotlin";
            String snippet = extract(id, Files.readAllLines(file), language);
            System.out.write(snippet.getBytes(StandardCharsets.UTF_8));
        } catch (IllegalArgumentException error) {
            System.err.printf("%s: checked example '%s': %s%n", file, id, error.getMessage());
            System.exit(1);
        }
    }

    private static String extract(String id, List<String> lines, String language) {
        String name = switch (language) {
            case "kotlin" -> "Kotlin";
            case "groovy" -> "Groovy";
            case "sh" -> "sh";
            default -> throw new IllegalArgumentException("unsupported language: " + language);
        };
        String invalidFence = "missing, empty, or unclosed " + name + " fence";
        String marker = "<!-- checked-example: " + id + " -->";
        int start = findMarker(marker, lines) + 1;
        while (start < lines.size() && lines.get(start).isBlank()) {
            start++;
        }
        if (start == lines.size() || !lines.get(start).matches("```" + language + "[ \t]*")) {
            throw new IllegalArgumentException(invalidFence);
        }
        int end = findClosingFence("```", 0, lines, start + 1);
        String snippet = String.join("\n", lines.subList(start + 1, end));
        if (end == lines.size() || snippet.isBlank()) {
            throw new IllegalArgumentException(invalidFence);
        }
        return snippet + "\n";
    }

    private static int findMarker(String marker, List<String> lines) {
        int found = -1;
        boolean inPre = false;
        for (int i = 0; i < lines.size(); i++) {
            String line = lines.get(i);
            if (inPre || PRE_OPEN.matcher(line).lookingAt()) {
                inPre = !PRE_CLOSE.matcher(line).find();
                continue;
            }
            var item = LIST_ITEM.matcher(line);
            int indent = item.lookingAt() ? item.end() : 0;
            var fence = FENCE.matcher(line).region(indent, line.length());
            if (fence.matches() && (fence.group(1).startsWith("~") || !fence.group(2).contains("`"))) {
                i = findClosingFence(fence.group(1), indent, lines, i + 1);
            } else if (line.equals(marker)) {
                if (found >= 0) {
                    throw new IllegalArgumentException("duplicate marker");
                }
                found = i;
            }
        }
        if (found < 0) {
            throw new IllegalArgumentException("missing marker");
        }
        return found;
    }

    private static int findClosingFence(String opening, int indent, List<String> lines, int start) {
        String prefix = " ".repeat(indent);
        for (int i = start; i < lines.size(); i++) {
            String line = lines.get(i);
            if (line.isBlank()) {
                continue;
            }
            if (!line.startsWith(prefix)) {
                return i - 1; // Resume marker scanning on the first line outside the list item.
            }
            var fence = FENCE.matcher(line).region(indent, line.length());
            if (fence.matches() && fence.group(1).startsWith(opening) && fence.group(2).matches("[ \t]*")) {
                return i;
            }
        }
        return lines.size();
    }
}
