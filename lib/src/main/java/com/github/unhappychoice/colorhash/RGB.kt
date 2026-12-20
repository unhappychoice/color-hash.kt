package com.github.unhappychoice.colorhash

import android.graphics.Color
import kotlin.math.pow

data class RGB(val red: Int, val green: Int, val blue: Int) {
    init {
        require(red in 0..255) { "red must be in 0..255: $red" }
        require(green in 0..255) { "green must be in 0..255: $green" }
        require(blue in 0..255) { "blue must be in 0..255: $blue" }
    }

    override fun hashCode(): Int = (red shl 16) or (green shl 8) or blue

    fun toHex(): String = hexFromChannels(red, green, blue)

    fun toColor(): Int = Color.rgb(red, green, blue)

    /** Returns this background and the higher-contrast text color, preferring black on ties. */
    fun toColorPair(): ColorPair = colorPairFromChannels(red, green, blue)
}

internal fun hexFromChannels(red: Int, green: Int, blue: Int): String = buildString(7) {
    append('#')
    appendHexChannel(red)
    appendHexChannel(green)
    appendHexChannel(blue)
}

private fun StringBuilder.appendHexChannel(channel: Int) {
    append(HEX_DIGITS[channel ushr 4])
    append(HEX_DIGITS[channel and 0x0f])
}

internal fun colorPairFromChannels(red: Int, green: Int, blue: Int): ColorPair {
    val luminance = 0.2126 * linearize(red) +
            0.7152 * linearize(green) +
            0.0722 * linearize(blue)
    val blackContrast = (luminance + 0.05) / 0.05
    val whiteContrast = 1.05 / (luminance + 0.05)
    val foreground = if (blackContrast >= whiteContrast) Color.BLACK else Color.WHITE
    return ColorPair(Color.rgb(red, green, blue), foreground)
}

private const val HEX_DIGITS = "0123456789abcdef"

internal fun linearize(channel: Int): Double = LINEAR_SRGB[channel]

private val LINEAR_SRGB = DoubleArray(256) { channel ->
    val srgb = channel / 255.0
    if (srgb <= 0.04045) srgb / 12.92 else ((srgb + 0.055) / 1.055).pow(2.4)
}
