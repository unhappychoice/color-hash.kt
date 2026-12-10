package com.github.unhappychoice.colorhash

import java.util.Collections

fun String.toColor(): Int {
    val hash = bkdrHash(this)
    val hue = interpolateHue(hash, DEFAULT_MIN_HUE, DEFAULT_MAX_HUE)
    return withHashHSL(hash, DEFAULT_PALETTE, DEFAULT_PALETTE, hue, ::packHSL)
}

class ColorHash private constructor(
        val string: String,
        lightness: List<Double>,
        saturation: List<Double>,
        val minHue: Int,
        val maxHue: Int,
        private val hueRanges: List<HueRange>?
) {
    constructor(
        string: String,
        lightness: List<Double> = DEFAULT_PALETTE,
        saturation: List<Double> = DEFAULT_PALETTE,
        minHue: Int = DEFAULT_MIN_HUE,
        maxHue: Int = DEFAULT_MAX_HUE
    ) : this(string, lightness, saturation, minHue, maxHue, null)

    val lightness: List<Double> = snapshotPalette(lightness)
    val saturation: List<Double> = snapshotPalette(saturation)

    companion object {
        val SEED = 131L
        val SEED2 = 137L
        val MAX_SAFE_LONG = 65745979961613L

        /** Creates a color hash that gives each entry in the ordered list equal weight. */
        fun withHueRanges(
            string: String,
            hueRanges: List<HueRange>,
            lightness: List<Double> = DEFAULT_PALETTE,
            saturation: List<Double> = DEFAULT_PALETTE
        ): ColorHash {
            val ranges = ArrayList(hueRanges)
            require(ranges.isNotEmpty()) { "hueRanges must contain at least one entry" }
            if (ranges.size == 1) {
                val range = ranges[0]
                return ColorHash(string, lightness, saturation, range.min, range.max)
            }
            return ColorHash(string, lightness, saturation, DEFAULT_MIN_HUE, DEFAULT_MAX_HUE, ranges)
        }
    }

    fun toHSL(): HSL = withValidatedHSL(::HSL)

    fun toRGB() = toHSL().toRGB()

    fun toRGB(palette: List<RGB>): RGB {
        require(palette.isNotEmpty()) { "palette must contain at least one entry" }
        if (palette.size == 1) return palette[0]
        return palette[hashIndex(rawHash, palette.size)]
    }

    fun toHexString(): String = withValidatedHSL { hue, saturation, lightness ->
        withRGBChannels(hue, saturation, lightness, ::hexFromChannels)
    }

    fun toColor(): Int = withValidatedHSL(::packHSL)

    /** Returns the hashed background and the higher-contrast text color, preferring black on ties. */
    fun toColorPair(): ColorPair = withValidatedHSL { hue, saturation, lightness ->
        withRGBChannels(hue, saturation, lightness, ::colorPairFromChannels)
    }

    private inline fun <T> withValidatedHSL(convert: (Double, Double, Double) -> T): T {
        require(saturation.isNotEmpty()) { "saturation must contain at least one entry" }
        require(lightness.isNotEmpty()) { "lightness must contain at least one entry" }
        require(saturationValidation.hasOnlyFiniteValues) { "saturation must contain only finite values" }
        require(lightnessValidation.hasOnlyFiniteValues) { "lightness must contain only finite values" }
        require(saturationValidation.hasOnlyUnitIntervalValues) { "saturation entries must be between 0.0 and 1.0" }
        require(lightnessValidation.hasOnlyUnitIntervalValues) { "lightness entries must be between 0.0 and 1.0" }
        if (minHue == maxHue && saturation.size == 1 && lightness.size == 1) {
            return convert(minHue.toDouble(), saturation[0], lightness[0])
        }
        val hash = rawHash
        val range = hueRanges?.let { it[hashIndex(hash, it.size)] }
        val hue = interpolateHue(hash, range?.min ?: minHue, range?.max ?: maxHue)
        return withHashHSL(hash, lightness, saturation, hue, convert)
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

private fun hashIndex(rawHash: Long, size: Int): Int =
    ((rawHash xor (rawHash ushr 7)) % size).toInt()

private fun interpolateHue(rawHash: Long, minHue: Int, maxHue: Int): Double =
    (rawHash % HUE_BUCKET_COUNT).toDouble() / HUE_BUCKET_COUNT * (maxHue.toDouble() - minHue) + minHue

private fun List<Double>.paletteValidation(): PaletteValidation = when {
    this === DEFAULT_PALETTE -> DEFAULT_PALETTE_VALIDATION
    this is PreparedPalette -> validation
    else -> PaletteValidation(this)
}

private inline fun <T> withHashHSL(
    rawHash: Long,
    lightness: List<Double>,
    saturation: List<Double>,
    hue: Double,
    convert: (Double, Double, Double) -> T
): T {
    val saturationHash = rawHash / 360
    val sat = saturation[(saturationHash % saturation.size).toInt()]
    val lightnessHash = saturationHash / saturation.size
    val light = lightness[(lightnessHash % lightness.size).toInt()]
    return convert(hue, sat, light)
}

internal fun bkdrHash(string: String): Long {
    val initialHash = if (string.startsWith('\u0000')) 1L else 0L
    val hash = string.fold(initialHash, ::hashStep)
    return hashStep(hash, 'x')
}

private fun hashStep(acc: Long, value: Char): Long {
    val reduced = if (acc > ColorHash.MAX_SAFE_LONG) acc % ColorHash.MAX_SAFE_LONG else acc
    return reduced * ColorHash.SEED + value.code.toLong()
}
