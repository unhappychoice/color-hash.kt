package com.github.unhappychoice.colorhash

/** Opaque Android color ints for a background and its text. */
data class ColorPair(val background: Int, val foreground: Int) {
    init {
        require(background ushr 24 == 255) { "background must be opaque: $background" }
        require(foreground ushr 24 == 255) { "foreground must be opaque: $foreground" }
    }
}
