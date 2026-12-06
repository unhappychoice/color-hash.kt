package com.github.unhappychoice.colorhash

import android.graphics.Color
import java.util.Collections
import kotlin.math.pow

fun String.toColor() = withHashHSL(
    bkdrHash(this),
    DEFAULT_PALETTE,
    DEFAULT_PALETTE,
    DEFAULT_MIN_HUE,
    DEFAULT_MAX_HUE
) { hue, saturation, lightness ->
    withRGBChannels(hue, saturation, lightness) { red, green, blue ->
        Color.rgb(red, green, blue)
    }
}

class ColorHash(
        val string: String,
        lightness: List<Double> = DEFAULT_PALETTE,
        saturation: List<Double> = DEFAULT_PALETTE,
        val minHue: Int = DEFAULT_MIN_HUE,
        val maxHue: Int = DEFAULT_MAX_HUE
) {
    val lightness: List<Double> = snapshotPalette(lightness)
    val saturation: List<Double> = snapshotPalette(saturation)

    companion object {
        val SEED = 131L
        val SEED2 = 137L
        val MAX_SAFE_LONG = 65745979961613L
    }

    fun toHSL(): HSL {
        require(saturation.isNotEmpty()) { "saturation must contain at least one entry" }
        require(lightness.isNotEmpty()) { "lightness must contain at least one entry" }
        require(saturationValidation.hasOnlyFiniteValues) { "saturation must contain only finite values" }
        require(lightnessValidation.hasOnlyFiniteValues) { "lightness must contain only finite values" }
        require(saturationValidation.hasOnlyUnitIntervalValues) { "saturation entries must be between 0.0 and 1.0" }
        require(lightnessValidation.hasOnlyUnitIntervalValues) { "lightness entries must be between 0.0 and 1.0" }
        return withHashHSL(rawHash, lightness, saturation, minHue, maxHue, ::HSL)
    }

    fun toRGB() = toHSL().toRGB()

    fun toRGB(palette: List<RGB>): RGB {
        require(palette.isNotEmpty()) { "palette must contain at least one entry" }
        return palette[(rawHash % palette.size).toInt()]
    }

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

    private fun snapshotPalette(palette: List<Double>): List<Double> =
        if (palette === DEFAULT_PALETTE || palette is PreparedPalette) palette
        else Collections.unmodifiableList(ArrayList(palette))

    private val lightnessValidation = this.lightness.paletteValidation()
    private val saturationValidation = this.saturation.paletteValidation()
    private val rawHash by lazy { bkdrHash(string) }
}

private val DEFAULT_PALETTE: List<Double> =
    Collections.unmodifiableList(listOf(0.35, 0.5, 0.65))
private val DEFAULT_PALETTE_VALIDATION = PaletteValidation(DEFAULT_PALETTE)
private const val DEFAULT_MIN_HUE = 0
private const val DEFAULT_MAX_HUE = 360
private const val HUE_BUCKET_COUNT = 359

private fun List<Double>.paletteValidation(): PaletteValidation = when {
    this === DEFAULT_PALETTE -> DEFAULT_PALETTE_VALIDATION
    this is PreparedPalette -> validation
    else -> PaletteValidation(this)
}

private inline fun <T> withHashHSL(
    rawHash: Long,
    lightness: List<Double>,
    saturation: List<Double>,
    minHue: Int,
    maxHue: Int,
    convert: (Double, Double, Double) -> T
): T {
    val hue = (rawHash % HUE_BUCKET_COUNT).toDouble() / HUE_BUCKET_COUNT *
        (maxHue.toDouble() - minHue) + minHue
    val saturationHash = rawHash / 360
    val sat = saturation[(saturationHash % saturation.size).toInt()]
    val lightnessHash = saturationHash / saturation.size
    val light = lightness[(lightnessHash % lightness.size).toInt()]
    return convert(hue, sat, light)
}

private fun bkdrHash(string: String): Long {
    val hash = string.fold(0L, ::hashStep)
    return hashStep(hash, 'x')
}

private fun hashStep(acc: Long, value: Char): Long {
    val reduced = if (acc > ColorHash.MAX_SAFE_LONG) acc / ColorHash.SEED2 else acc
    return reduced * ColorHash.SEED + value.code.toLong()
}
