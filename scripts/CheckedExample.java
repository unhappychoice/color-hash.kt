import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.regex.Pattern;

public class CheckedExample {
    private static final Pattern FENCE = Pattern.compile(" {0,3}(`{3,}|~{3,})(.*)");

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
        int end = findClosingFence("```", lines, start + 1);
        String snippet = String.join("\n", lines.subList(start + 1, end));
        if (end == lines.size() || snippet.isBlank()) {
            throw new IllegalArgumentException(invalidFence);
        }
        return snippet + "\n";
    }

    private static int findMarker(String marker, List<String> lines) {
        int found = -1;
        for (int i = 0; i < lines.size(); i++) {
            String line = lines.get(i);
            var fence = FENCE.matcher(line);
            if (fence.matches() && (fence.group(1).startsWith("~") || !fence.group(2).contains("`"))) {
                i = findClosingFence(fence.group(1), lines, i + 1);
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

    private static int findClosingFence(String opening, List<String> lines, int start) {
        for (int i = start; i < lines.size(); i++) {
            var fence = FENCE.matcher(lines.get(i));
            if (fence.matches() && fence.group(1).startsWith(opening) && fence.group(2).matches("[ \t]*")) {
                return i;
            }
        }
        return lines.size();
    }
}
