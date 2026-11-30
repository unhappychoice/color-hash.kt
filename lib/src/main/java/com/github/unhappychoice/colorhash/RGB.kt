package com.github.unhappychoice.colorhash

import android.graphics.Color

data class RGB(val red: Int, val green: Int, val blue: Int) {
    init {
        require(red in 0..255) { "red must be in 0..255: $red" }
        require(green in 0..255) { "green must be in 0..255: $green" }
        require(blue in 0..255) { "blue must be in 0..255: $blue" }
    }

    fun toHex(): String = buildString(7) {
        append('#')
        appendHexChannel(red)
        appendHexChannel(green)
        appendHexChannel(blue)
    }

    fun toColor(): Int = Color.rgb(red, green, blue)

    private fun StringBuilder.appendHexChannel(channel: Int) {
        if (channel < 16) append('0')
        append(Integer.toHexString(channel))
    }
}
