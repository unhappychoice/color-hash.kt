package com.github.unhappychoice.colorhash

import android.graphics.Color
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
        hueRanges: HueRangeSnapshot?
) {
    constructor(
        string: String,
        lightness: List<Double> = DEFAULT_PALETTE,
        saturation: List<Double> = DEFAULT_PALETTE,
        minHue: Int = DEFAULT_MIN_HUE,
        maxHue: Int = DEFAULT_MAX_HUE
    ) : this(string, lightness, saturation, minHue, maxHue, null)

    val lightness: List<Double> = snapshotPalette(lightness)
    val saturation: List<Double> =
        if (saturation === lightness) this.lightness else snapshotPalette(saturation)

    /** Immutable snapshot of the interpolation endpoints in selection order. */
    val hueRanges: List<HueRange> =
        hueRanges ?: if (minHue == DEFAULT_MIN_HUE && maxHue == DEFAULT_MAX_HUE) {
            DEFAULT_HUE_RANGES
        } else {
            HueRangeSnapshot(Collections.singletonList(HueRange(minHue, maxHue)))
        }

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
            val ranges = hueRanges as? HueRangeSnapshot ?: HueRangeSnapshot(ArrayList(hueRanges))
            require(ranges.isNotEmpty()) { "hueRanges must contain at least one entry" }
            if (ranges.size == 1) {
                val range = ranges[0]
                return ColorHash(string, lightness, saturation, range.min, range.max, ranges)
            }
            return ColorHash(
                string, lightness, saturation, DEFAULT_MIN_HUE, DEFAULT_MAX_HUE,
                ranges
            )
        }

        /**
         * Assigns distinct swatches in natural string order. Equal swatches keep their first position.
         * Changing the set of IDs can change assignments.
         * @throws IllegalArgumentException if there are fewer distinct swatches than distinct IDs.
         */
        fun assignRGB(ids: Iterable<String>, palette: List<RGB>): Map<String, RGB> {
            val iterator = ids.iterator()
            if (!iterator.hasNext()) return emptyMap()

            val swatches = if (palette is PreparedRGBPalette) palette.distinctSwatches else palette.distinct()
            val orderedIds = sortedSetOf<String>()
            iterator.forEach { id ->
                orderedIds.add(id)
                require(orderedIds.size <= swatches.size) {
                    "palette must contain at least one distinct swatch per distinct ID"
                }
            }

            val available = AvailableSwatches(swatches.size, orderedIds.size)
            return orderedIds.associateWith { id ->
                val start = hashIndex(bkdrHash(id), swatches.size)
                swatches[available.takeFrom(start)]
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
        return palette[hashIndex(rawHash, palette.size)]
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
            if (saturation.size == 1 && saturation[0] == 0.0) {
                val channel = grayscaleChannel(value)
                return convert(channel, channel, channel)
            }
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
        val hash = rawHash
        val range = hueRanges[hashIndex(hash, hueRanges.size)]
        val hue = interpolateHue(hash, range.min, range.max)
        return withHashHSL(hash, lightness, saturation, hue, convert)
    }

    private fun snapshotPalette(palette: List<Double>): List<Double> =
        if (palette === DEFAULT_PALETTE || palette is PreparedPalette) palette
        else Collections.unmodifiableList(ArrayList(palette))

    private val lightnessValidation = this.lightness.paletteValidation()
    private val saturationValidation =
        if (this.saturation === this.lightness) lightnessValidation else this.saturation.paletteValidation()
    private val rawHash by lazy { bkdrHash(string) }
}

private class HueRangeSnapshot(private val ranges: List<HueRange>) :
    java.util.AbstractList<HueRange>(), RandomAccess {
    override val size: Int
        get() = ranges.size

    override fun get(index: Int): HueRange = ranges[index]
}

private class AvailableSwatches(private val size: Int, assignmentCount: Int) {
    // Keep the compact array for denser batches, where map entries cost more per index.
    private val dense = if (assignmentCount > size / 16) IntArray(size + 1) { it } else null
    private val sparse = if (dense == null) HashMap<Int, Int>() else null

    fun takeFrom(start: Int): Int {
        val candidate = find(start)
        val index = if (candidate == size) find(0) else candidate
        setSuccessor(index, find(index + 1))
        return index
    }

    // The last entry marks the end of the palette. Compress paths as occupied runs grow.
    private fun find(start: Int): Int {
        var index = start
        var next = successor(index)
        while (next != index) {
            val forward = successor(next)
            setSuccessor(index, forward)
            index = forward
            next = successor(index)
        }
        return index
    }

    private fun successor(index: Int): Int = dense?.get(index) ?: sparse?.get(index) ?: index

    private fun setSuccessor(index: Int, next: Int) {
        if (dense != null) dense[index] = next else sparse!![index] = next
    }
}

private val DEFAULT_PALETTE: List<Double> =
    Collections.unmodifiableList(listOf(0.35, 0.5, 0.65))
private val DEFAULT_PALETTE_VALIDATION = PaletteValidation(DEFAULT_PALETTE)
private const val DEFAULT_MIN_HUE = 0
private const val DEFAULT_MAX_HUE = 360
private val DEFAULT_HUE_RANGES =
    HueRangeSnapshot(Collections.singletonList(HueRange(DEFAULT_MIN_HUE, DEFAULT_MAX_HUE)))
private const val HUE_BUCKET_COUNT = 359
private const val NON_ASCII_MARKER = 0x80
private const val LEADING_NUL_MARKER = 0x81L
private const val HASH_DIGIT_MASK = 0x7f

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
    // Reserve a digit below the multiplier that no encoded code unit emits.
    val initialHash = if (string.startsWith('\u0000')) LEADING_NUL_MARKER else 0L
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
