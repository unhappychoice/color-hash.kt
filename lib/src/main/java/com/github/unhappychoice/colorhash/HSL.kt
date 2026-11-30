package com.github.unhappychoice.colorhash

import android.graphics.Color

data class HSL(val hue: Double, val saturation: Double, val lightness: Double) {
    fun toRGB(): RGB {
        val q = when {
            (lightness < 0.5) -> lightness * (1f + saturation)
            else -> lightness + saturation - lightness * saturation
        }

        val p = 2f * lightness - q

        return RGB(
            channel(hue + 120.0, p, q),
            channel(hue, p, q),
            channel(hue - 120.0, p, q)
        )
    }

    fun toColor(): Int {
        val array = floatArrayOf(hue.toFloat(), saturation.toFloat(), lightness.toFloat())
        return Color.HSVToColor(array)
    }

    private fun channel(hue: Double, p: Double, q: Double): Int {
        val wrappedHue = when {
            hue < 0.0 -> hue + 360.0
            hue > 360.0 -> hue - 360.0
            else -> hue
        }

        val value = when {
            wrappedHue < 60.0 -> p + (q - p) * (wrappedHue / 60.0)
            wrappedHue < 180.0 -> q
            wrappedHue < 240.0 -> p + (q - p) * ((240.0 - wrappedHue) / 60.0)
            else -> p
        }
        return Math.max(0, Math.round(value * 255).toInt())
    }
}
