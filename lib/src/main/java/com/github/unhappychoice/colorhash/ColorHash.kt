package com.github.unhappychoice.colorhash

import android.graphics.Color
import java.util.Collections

fun String.toColor() = withHashHSL(
    bkdrHash(this),
    DEFAULT_PALETTE,
    DEFAULT_PALETTE,
    DEFAULT_MIN_HUE,
    DEFAULT_MAX_HUE,
    ::packHSL
)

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

        /**
         * Assigns distinct swatches in natural string order. Equal swatches keep their first position.
         * Changing the set of IDs can change assignments.
         * @throws IllegalArgumentException if there are fewer distinct swatches than distinct IDs.
         */
        fun assignRGB(ids: Iterable<String>, palette: List<RGB>): Map<String, RGB> {
            val orderedIds = ids.toSortedSet()
            val swatches = palette.distinct()
            require(orderedIds.size <= swatches.size) {
                "palette must contain at least one distinct swatch per distinct ID"
            }

            val used = BooleanArray(swatches.size)
            return orderedIds.associateWith { id ->
                var index = rgbPaletteIndex(bkdrHash(id), swatches.size)
                while (used[index]) index = (index + 1) % swatches.size
                used[index] = true
                swatches[index]
            }
        }
    }

    fun toHSL(): HSL {
        validatePalettes()
        return withHSL(::HSL)
    }

    fun toRGB(): RGB = withRenderedChannels(::RGB)

    fun toRGB(palette: List<RGB>): RGB {
        require(palette.isNotEmpty()) { "palette must contain at least one entry" }
        if (palette.size == 1) return palette[0]
        return palette[rgbPaletteIndex(rawHash, palette.size)]
    }

    fun toHexString(): String = withRenderedChannels(::hexFromChannels)

    fun toColor(): Int = withRenderedChannels(Color::rgb)

    /** Returns the hashed background and the higher-contrast text color, preferring black on ties. */
    fun toColorPair(): ColorPair = withRenderedChannels(::colorPairFromChannels)

    private inline fun <T> withRenderedChannels(convert: (Int, Int, Int) -> T): T {
        validatePalettes()
        if (lightness.size == 1) {
            val value = lightness[0]
            if (value == 0.0) return convert(0, 0, 0)
            if (value == 1.0) return convert(255, 255, 255)
        }
        return withHSL { hue, saturation, lightness ->
            withRGBChannels(hue, saturation, lightness, convert)
        }
    }

    private fun validatePalettes() {
        require(saturation.isNotEmpty()) { "saturation must contain at least one entry" }
        require(lightness.isNotEmpty()) { "lightness must contain at least one entry" }
        require(saturationValidation.hasOnlyFiniteValues) { "saturation must contain only finite values" }
        require(lightnessValidation.hasOnlyFiniteValues) { "lightness must contain only finite values" }
        require(saturationValidation.hasOnlyUnitIntervalValues) { "saturation entries must be between 0.0 and 1.0" }
        require(lightnessValidation.hasOnlyUnitIntervalValues) { "lightness entries must be between 0.0 and 1.0" }
    }

    private inline fun <T> withHSL(convert: (Double, Double, Double) -> T): T {
        if (minHue == maxHue && saturation.size == 1 && lightness.size == 1) {
            return convert(minHue.toDouble(), saturation[0], lightness[0])
        }
        return withHashHSL(rawHash, lightness, saturation, minHue, maxHue, convert)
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
private const val NON_ASCII_MARKER = 0x80
private const val HASH_DIGIT_MASK = 0x7f

private fun rgbPaletteIndex(hash: Long, size: Int): Int =
    ((hash xor (hash ushr 7)) % size).toInt()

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

internal fun bkdrHash(string: String): Long {
    val initialHash = if (string.startsWith('\u0000')) 1L else 0L
    val hash = string.fold(initialHash) { acc, value -> hashCodeUnit(acc, value.code) }
    return hashStep(hash, 'x'.code)
}

private fun hashCodeUnit(acc: Long, code: Int): Long {
    if (code < NON_ASCII_MARKER) return hashStep(acc, code)

    // Use an escape marker and three digits, all smaller than the hash multiplier.
    val marked = hashStep(acc, NON_ASCII_MARKER)
    val high = hashStep(marked, code ushr 14)
    val middle = hashStep(high, (code ushr 7) and HASH_DIGIT_MASK)
    return hashStep(middle, code and HASH_DIGIT_MASK)
}

private fun hashStep(acc: Long, digit: Int): Long {
    val reduced = if (acc > ColorHash.MAX_SAFE_LONG) acc % ColorHash.MAX_SAFE_LONG else acc
    return reduced * ColorHash.SEED + digit
}
