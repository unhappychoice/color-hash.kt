javac -Xlint:all -Werror -d "${test_dir:?Set test_dir before sourcing extract-example.sh}" scripts/CheckedExample.java

extract_example() {
    java -cp "$test_dir" CheckedExample "$1" "$2"
}
