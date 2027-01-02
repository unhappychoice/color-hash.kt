package com.github.unhappychoice.colorhash

import java.math.BigDecimal
import java.math.RoundingMode
import kotlin.math.abs
import kotlin.math.floor

data class HSL(val hue: Double, val saturation: Double, val lightness: Double) {
    fun toRGB(): RGB = withRGBChannels(hue, saturation, lightness, ::RGB)

    fun toColor(): Int = packHSL(hue, saturation, lightness)
}

internal fun packHSL(hue: Double, saturation: Double, lightness: Double): Int =
    withRGBChannels(hue, saturation, lightness, ::packColor)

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
        val gray = grayscaleChannel(lightness)
        return convert(gray, gray, gray)
    }

    val q = when {
        lightness < 0.5 -> lightness * (1f + saturation)
        else -> lightness + saturation - lightness * saturation
    }
    val p = 2f * lightness - q

    val wrappedHue = hue.mod(360.0)

    val red = channel(wrappedHue + 120.0, p, q, hue, saturation, lightness)
    val green = channel(wrappedHue, p, q, hue, saturation, lightness)
    val blue = channel(wrappedHue - 120.0, p, q, hue, saturation, lightness)
    if (red >= 0 && green >= 0 && blue >= 0) {
        return convert(red, green, blue)
    }

    val exact = ExactChannels(hue, saturation, lightness)
    return convert(
        exact.channel(red, 120),
        exact.channel(green, 0),
        exact.channel(blue, -120)
    )
}

internal fun grayscaleChannel(lightness: Double): Int = roundChannel(lightness) { lower ->
    // Near the half step, scaling by 256 and subtracting the nearby midpoint are both exact.
    if (lightness * 256 - (lower + 0.5) >= lightness) lower + 1 else lower
}

private const val EXACT_HUE = -1
private const val EXACT_P = -2
private const val EXACT_Q = -3

private fun channel(
    hue: Double,
    p: Double,
    q: Double,
    originalHue: Double,
    saturation: Double,
    lightness: Double
): Int {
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
    return roundChannel(value) { lower ->
        val result = when {
            wrappedHue > 60.0 && wrappedHue < 180.0 -> EXACT_Q
            wrappedHue > 240.0 && wrappedHue < 360.0 -> EXACT_P
            lightness == 0.5 && originalHue == floor(originalHue) -> {
                // The scaled channel is 127.5 + 17 * (distance - 30) * saturation / 4.
                val distance = minOf(wrappedHue, 240.0 - wrappedHue).toInt().coerceAtLeast(0)
                roundScaled(lower, saturation, 17 * (distance - 30), 4 * (lower - 127))
            }
            // Wrapping and offsets can round adjacent hues onto a boundary or midpoint.
            else -> when (abs(originalHue % 60.0)) {
                0.0 -> if (wrappedHue in 60.0..180.0) EXACT_Q else EXACT_P
                30.0 -> grayscaleChannel(lightness)
                else -> EXACT_HUE
            }
        }
        if (result == EXACT_P || result == EXACT_Q) {
            val signed = if (result == EXACT_P) -saturation else saturation
            when (lightness) {
                0.25 -> return@roundChannel roundEndpoint(lower, signed, 4 * lower + 2 - 255)
                0.5 -> return@roundChannel roundEndpoint(lower, signed, 2 * lower + 1 - 255)
                0.75 -> return@roundChannel roundEndpoint(lower, signed, 4 * lower + 2 - 3 * 255)
            }
        }
        if (saturation == 0.5) return@roundChannel when (result) {
            EXACT_P -> halfSaturationEndpoint(lower, lightness, isUpper = false)
            EXACT_Q -> halfSaturationEndpoint(lower, lightness, isUpper = true)
            else -> result
        }
        // At full saturation only the nonzero p or the subunit q can be near a half step.
        if (saturation != 1.0) result else when (result) {
            EXACT_P -> grayscaleChannel(2.0 * lightness - 1.0)
            EXACT_Q -> grayscaleChannel(2.0 * lightness)
            // With integer distance d, the scaled channel is 17d/8 or (1020 + 17d)/8.
            // A near tie on this eighth-step grid is exact.
            EXACT_HUE -> if ((lightness == 0.25 || lightness == 0.75) &&
                originalHue == floor(originalHue)) lower + 1 else result
            else -> result
        }
    }
}

private fun roundEndpoint(lower: Int, signedSaturation: Double, threshold: Int): Int {
    // For (n ± s) / d, round up when 255 * (±s) >= d * (lower + 0.5) - 255 * n.
    // Scaling by 256 and subtracting the nearby threshold are exact.
    return if (256 * signedSaturation - threshold >= signedSaturation) lower + 1 else lower
}

private fun halfSaturationEndpoint(lower: Int, lightness: Double, isUpper: Boolean): Int {
    // Twice the endpoint is L or 3L below half lightness, and 3L - 1 or L + 1 above.
    val scale = if (isUpper == (lightness < 0.5)) 765 else 255
    val offset = when {
        lightness < 0.5 -> 0
        isUpper -> 255
        else -> -255
    }
    return roundScaled(lower, lightness, scale, 2 * lower + 1 - offset)
}

private fun roundScaled(lower: Int, value: Double, scale: Int, threshold: Int): Int {
    // Compare in units of one ULP. Near a half step both sides fit in a Long
    // because the 53-bit significand is multiplied by at most 765 in magnitude.
    val unit = Math.ulp(value)
    val scaled = (value / unit).toLong() * scale
    return if (scaled >= (threshold / unit).toLong()) lower + 1 else lower
}

private inline fun roundChannel(value: Double, exact: (Int) -> Int): Int {
    val scaled = value * 255
    val lower = floor(scaled)
    // Recalculate near half steps, where floating-point error can change the rounding direction.
    return if (abs(scaled - lower - 0.5) < 1e-12) exact(lower.toInt())
    else Math.max(0, Math.round(scaled).toInt())
}

internal class ExactChannels(hue: Double, saturation: Double, lightness: Double) {
    private val baseHue by lazy(LazyThreadSafetyMode.NONE) { BigDecimal(hue) }
    private val p: BigDecimal
    private val q: BigDecimal

    init {
        val l = BigDecimal(lightness)
        val chroma = (if (lightness < 0.5) l else BigDecimal.ONE - l) * BigDecimal(saturation)
        p = l - chroma
        q = l + chroma
    }

    fun channel(result: Int, offset: Int): Int = when (result) {
        EXACT_P -> roundEndpoint(p)
        EXACT_Q -> roundEndpoint(q)
        EXACT_HUE -> interpolate(offset)
        else -> result
    }

    private fun roundEndpoint(value: BigDecimal): Int =
        (value * 255.toBigDecimal()).setScale(0, RoundingMode.HALF_UP).toInt()

    private fun interpolate(offset: Int): Int {
        val sixty = 60.toBigDecimal()
        val turn = 360.toBigDecimal()
        val shifted = (baseHue + offset.toBigDecimal()).remainder(turn)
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
}
