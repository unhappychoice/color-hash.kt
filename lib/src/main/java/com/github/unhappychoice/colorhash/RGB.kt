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
        if (channel in 0..255) {
            append(HEX_DIGITS[channel ushr 4])
            append(HEX_DIGITS[channel and 0x0f])
        } else {
            if (channel < 0) append('0')
            append(Integer.toHexString(channel))
        }
    }
}

private const val HEX_DIGITS = "0123456789abcdef"
