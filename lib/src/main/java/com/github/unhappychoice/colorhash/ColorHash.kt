package com.github.unhappychoice.colorhash

import java.util.Collections

fun String.toColor() = hashToHSL(
    bkdrHash(this),
    DEFAULT_PALETTE,
    DEFAULT_PALETTE,
    DEFAULT_MIN_HUE,
    DEFAULT_MAX_HUE
).toColor()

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
        require(saturation.all { it in 0.0..1.0 }) { "saturation entries must be between 0.0 and 1.0" }
        require(lightness.all { it in 0.0..1.0 }) { "lightness entries must be between 0.0 and 1.0" }
        return hashToHSL(rawHash, lightness, saturation, minHue, maxHue)
    }

    fun toRGB() = toHSL().toRGB()
    fun toHexString() = toRGB().toHex()
    fun toColor() = toRGB().toColor()

    private fun snapshotPalette(palette: List<Double>): List<Double> =
        if (palette === DEFAULT_PALETTE) palette else Collections.unmodifiableList(ArrayList(palette))

    private val rawHash by lazy { bkdrHash(string) }
}

private val DEFAULT_PALETTE: List<Double> =
    Collections.unmodifiableList(listOf(0.35, 0.5, 0.65))
private const val DEFAULT_MIN_HUE = 0
private const val DEFAULT_MAX_HUE = 360

private fun hashToHSL(
    rawHash: Long,
    lightness: List<Double>,
    saturation: List<Double>,
    minHue: Int,
    maxHue: Int
): HSL {
    val hue = ((rawHash % 359) / 1000f) * (maxHue - minHue) + minHue
    val saturationHash = rawHash / 360
    val sat = saturation[(saturationHash % saturation.size).toInt()]
    val lightnessHash = saturationHash / saturation.size
    val light = lightness[(lightnessHash % lightness.size).toInt()]
    return HSL(hue.toDouble(), sat, light)
}

private fun bkdrHash(string: String): Long {
    val hash = string.fold(0L, ::hashStep)
    return hashStep(hash, 'x')
}

private fun hashStep(acc: Long, value: Char): Long = when {
    acc > ColorHash.MAX_SAFE_LONG -> acc / ColorHash.SEED2
    else -> acc * ColorHash.SEED + value.code.toLong()
}
