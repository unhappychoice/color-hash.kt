javac -d "$test_dir" scripts/CheckedExample.java

extract_example() {
    java -cp "$test_dir" CheckedExample "$1" "$2"
}
