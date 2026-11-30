package com.github.unhappychoice.colorhash

import android.graphics.Color
import java.util.Collections
import kotlin.math.pow

fun String.toColor() = ColorHash(this).toColor()

class ColorHash(
        val string: String,
        val lightness: List<Double> = DEFAULT_PALETTE,
        val saturation: List<Double> = DEFAULT_PALETTE,
        val minHue: Int = 0,
        val maxHue: Int = 360
) {
    companion object {
        val SEED = 131L
        val SEED2 = 137L
        val MAX_SAFE_LONG = 65745979961613L
        private val DEFAULT_PALETTE: List<Double> =
            Collections.unmodifiableList(listOf(0.35, 0.5, 0.65))
    }

    fun toHSL(): HSL {
        var hash = rawHash

        val hue = ((hash % 359) / 1000f) * (maxHue - minHue) + minHue

        hash = (hash / 360).toLong()

        val sat = this.saturation[(hash % this.saturation.size).toInt()]

        hash = (hash / saturation.size).toLong()

        val light = this.lightness[(hash % this.lightness.size).toInt()]

        return HSL(hue.toDouble(), sat, light)
    }

    fun toRGB() = toHSL().toRGB()
    fun toHexString() = toRGB().toHex()
    fun toColor() = toRGB().toColor()

    /** Returns the hashed background and the higher-contrast text color, preferring black on ties. */
    fun toColorPair(): ColorPair {
        val rgb = toRGB()
        val luminance = 0.2126 * linearize(rgb.red) +
                0.7152 * linearize(rgb.green) +
                0.0722 * linearize(rgb.blue)
        val blackContrast = (luminance + 0.05) / 0.05
        val whiteContrast = 1.05 / (luminance + 0.05)
        val foreground = if (blackContrast >= whiteContrast) Color.BLACK else Color.WHITE
        return ColorPair(rgb.toColor(), foreground)
    }

    private fun linearize(channel: Int): Double {
        val srgb = channel / 255.0
        return if (srgb <= 0.04045) srgb / 12.92 else ((srgb + 0.055) / 1.055).pow(2.4)
    }

    private val rawHash by lazy { bkdrHash(string) }

    private fun bkdrHash(string: String): Long {
        val hash = string.fold(0L, ::hashStep)
        return hashStep(hash, 'x')
    }

    private fun hashStep(acc: Long, value: Char): Long = when {
        acc > MAX_SAFE_LONG -> acc / SEED2
        else -> acc * SEED + value.code.toLong()
    }
}
