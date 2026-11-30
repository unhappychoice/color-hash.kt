package com.github.unhappychoice.colorhash

import android.graphics.Color

data class RGB(val red: Int, val green: Int, val blue: Int) {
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
