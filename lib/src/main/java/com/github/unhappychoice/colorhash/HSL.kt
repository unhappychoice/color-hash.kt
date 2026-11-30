package com.github.unhappychoice.colorhash

import android.graphics.Color

data class HSL(val hue: Double, val saturation: Double, val lightness: Double) {
    fun toRGB(): RGB {
        val h = hue.mod(360.0) / 360.0

        val q = when {
            (lightness < 0.5) -> lightness * (1f + saturation)
            else -> lightness + saturation - lightness * saturation
        }

        val p = 2f * lightness - q

        return RGB(
            channel(h + 1f / 3f, p, q),
            channel(h, p, q),
            channel(h - 1f / 3f, p, q)
        )
    }

    fun toColor(): Int {
        val array = floatArrayOf(hue.toFloat(), saturation.toFloat(), lightness.toFloat())
        return Color.HSVToColor(array)
    }

    private fun channel(hue: Double, p: Double, q: Double): Int {
        val wrappedHue = when {
            hue < 0 -> hue + 1
            hue > 1 -> hue - 1
            else -> hue
        }

        val value = when {
            wrappedHue < 1f / 6f -> p + (q - p) * 6.0 * wrappedHue
            wrappedHue < 0.5 -> q
            wrappedHue < 2f / 3f -> p + (q - p) * 6.0 * (2f / 3f - wrappedHue)
            else -> p
        }
        return Math.max(0, Math.round(value * 255).toInt())
    }
}
