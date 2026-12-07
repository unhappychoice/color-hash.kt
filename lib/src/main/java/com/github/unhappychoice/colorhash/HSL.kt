package com.github.unhappychoice.colorhash

import android.graphics.Color

data class HSL(val hue: Double, val saturation: Double, val lightness: Double) {
    fun toRGB(): RGB = withRGBChannels(hue, saturation, lightness, ::RGB)

    fun toColor(): Int = packHSL(hue, saturation, lightness)
}

internal fun packHSL(hue: Double, saturation: Double, lightness: Double): Int =
    withRGBChannels(hue, saturation, lightness) { red, green, blue ->
        Color.rgb(red, green, blue)
    }

internal inline fun <T> withRGBChannels(
    hue: Double,
    saturation: Double,
    lightness: Double,
    convert: (Int, Int, Int) -> T
): T {
    require(hue.isFinite()) { "hue must be finite: $hue" }
    require(saturation in 0.0..1.0) { "saturation must be between 0.0 and 1.0: $saturation" }
    require(lightness in 0.0..1.0) { "lightness must be between 0.0 and 1.0: $lightness" }

    val q = when {
        lightness < 0.5 -> lightness * (1f + saturation)
        else -> lightness + saturation - lightness * saturation
    }
    val p = 2f * lightness - q

    val wrappedHue = hue.mod(360.0)

    return convert(
        channel(wrappedHue + 120.0, p, q),
        channel(wrappedHue, p, q),
        channel(wrappedHue - 120.0, p, q)
    )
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
