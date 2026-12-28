extract_release_version() {
    extract_revision "s|.*implementation 'com[.]github[.]unhappychoice:color-hash[.]kt:\([^']*\)'|\1|p"
}

extract_source_revision() {
    extract_revision "s|^\[$1\]: https://github[.]com/unhappychoice/color-hash[.]kt/tree/||p"
}

extract_source_checkout() {
    extract_revision 's|^git checkout --detach \([0-9a-f]\{40\}\)$|\1|p'
}

extract_revision() {
    sed -n -e "s/$(printf '\r')\$//" -e "$1"
}
