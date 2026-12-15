package com.github.unhappychoice.colorhash

import android.graphics.Color
import java.math.BigDecimal
import java.math.RoundingMode
import kotlin.math.abs
import kotlin.math.floor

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

    if (saturation == 0.0) {
        val gray = roundChannel(lightness) {
            (BigDecimal(lightness) * 255.toBigDecimal()).setScale(0, RoundingMode.HALF_UP).toInt()
        }
        return convert(gray, gray, gray)
    }

    val q = when {
        lightness < 0.5 -> lightness * (1f + saturation)
        else -> lightness + saturation - lightness * saturation
    }
    val p = 2f * lightness - q

    val wrappedHue = hue.mod(360.0)

    return convert(
        channel(wrappedHue + 120.0, p, q) { exactChannel(hue, 120, saturation, lightness) },
        channel(wrappedHue, p, q) { exactChannel(hue, 0, saturation, lightness) },
        channel(wrappedHue - 120.0, p, q) { exactChannel(hue, -120, saturation, lightness) }
    )
}

internal fun grayscaleChannel(lightness: Double): Int = roundChannel(lightness) {
    (BigDecimal(lightness) * 255.toBigDecimal()).setScale(0, RoundingMode.HALF_UP).toInt()
}

private inline fun channel(hue: Double, p: Double, q: Double, exact: () -> Int): Int {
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
    return roundChannel(value, exact)
}

private inline fun roundChannel(value: Double, exact: () -> Int): Int {
    val scaled = value * 255
    // Recalculate near half steps, where floating-point error can change the rounding direction.
    return if (abs(scaled - floor(scaled) - 0.5) < 1e-12) exact()
    else Math.max(0, Math.round(scaled).toInt())
}

private fun exactChannel(hue: Double, offset: Int, saturation: Double, lightness: Double): Int {
    val l = BigDecimal(lightness)
    val s = BigDecimal(saturation)
    val chroma = (if (lightness < 0.5) l else BigDecimal.ONE - l) * s
    val p = l - chroma
    val q = l + chroma
    val sixty = 60.toBigDecimal()
    val turn = 360.toBigDecimal()
    val shifted = (BigDecimal(hue) + offset.toBigDecimal()).remainder(turn)
    val wrapped = if (shifted.signum() < 0) shifted + turn else shifted
    // Keep the interpolation denominator until the final 8-bit rounding.
    val numerator = when {
        wrapped < sixty -> p * sixty + (q - p) * wrapped
        wrapped < 180.toBigDecimal() -> q * sixty
        wrapped < 240.toBigDecimal() -> p * sixty + (q - p) * (240.toBigDecimal() - wrapped)
        else -> p * sixty
    }
    return (numerator * 255.toBigDecimal()).divide(sixty, 0, RoundingMode.HALF_UP).toInt()
}
