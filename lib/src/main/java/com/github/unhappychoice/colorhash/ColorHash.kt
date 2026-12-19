package com.github.unhappychoice.colorhash

import java.util.Collections

fun String.toColor(): Int {
    val hash = bkdrHash(this)
    val hue = interpolateHue(hash, DEFAULT_MIN_HUE, DEFAULT_MAX_HUE)
    return withHashHSL(hash, DEFAULT_PALETTE.values, DEFAULT_PALETTE.values, hue, ::packHSL)
}

class ColorHash private constructor(
        val string: String,
        lightness: List<Double>,
        saturation: List<Double>,
        hueRanges: HueRangeSnapshot
) {
    constructor(
        string: String,
        lightness: List<Double> = DEFAULT_PALETTE.values,
        saturation: List<Double> = DEFAULT_PALETTE.values,
        minHue: Int = DEFAULT_MIN_HUE,
        maxHue: Int = DEFAULT_MAX_HUE
    ) : this(string, lightness, saturation, snapshotHueRange(minHue, maxHue))

    private val lightnessPalette = preparePalette(lightness)
    private val saturationPalette = preparePalette(saturation)

    val lightness: List<Double> get() = lightnessPalette.values
    val saturation: List<Double> get() = saturationPalette.values

    /** Immutable snapshot of the interpolation endpoints in selection order. */
    val hueRanges: List<HueRange> = hueRanges
    val minHue: Int = hueRanges.singleOrNull()?.min ?: DEFAULT_MIN_HUE
    val maxHue: Int = hueRanges.singleOrNull()?.max ?: DEFAULT_MAX_HUE

    companion object {
        val SEED = 131L
        val SEED2 = 137L
        val MAX_SAFE_LONG = 65745979961613L

        /** Creates a color hash that gives each entry in the ordered list equal weight. */
        fun withHueRanges(
            string: String,
            hueRanges: List<HueRange>,
            lightness: List<Double> = DEFAULT_PALETTE.values,
            saturation: List<Double> = DEFAULT_PALETTE.values
        ): ColorHash {
            val ranges = hueRanges as? HueRangeSnapshot ?: HueRangeSnapshot(ArrayList(hueRanges))
            require(ranges.isNotEmpty()) { "hueRanges must contain at least one entry" }
            return ColorHash(string, lightness, saturation, ranges)
        }

        /**
         * Assigns distinct swatches in natural string order. Equal swatches keep their first position.
         * Changing the set of IDs can change assignments.
         * @throws IllegalArgumentException if there are fewer distinct swatches than distinct IDs.
         */
        fun assignRGB(ids: Iterable<String>, palette: List<RGB>): Map<String, RGB> {
            val iterator = ids.iterator()
            if (!iterator.hasNext()) return emptyMap()

            val swatches = if (palette is PreparedRGBPalette) palette.distinctSwatches else palette.distinctSwatches()
            val orderedIds = sortedSetOf<String>()
            iterator.forEach { id ->
                orderedIds.add(id)
                require(orderedIds.size <= swatches.size) {
                    "palette must contain at least one distinct swatch per distinct ID"
                }
            }

            val available = AvailableSwatches(swatches.size, orderedIds.size)
            var remaining = swatches.size
            return orderedIds.associateWith { id ->
                val start = if (remaining == 1) 0 else hashIndex(bkdrHash(id), swatches.size)
                remaining--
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

    fun toColor(): Int = renderedColor

    /** Returns the hashed background and the higher-contrast text color, preferring black on ties. */
    fun toColorPair(): ColorPair = withRenderedChannels(::colorPairFromChannels)

    private inline fun <T> withRenderedChannels(convert: (Int, Int, Int) -> T): T {
        val color = renderedColor
        return convert((color ushr 16) and 0xff, (color ushr 8) and 0xff, color and 0xff)
    }

    private val renderedColor by lazy { renderColor() }

    private fun renderColor(): Int {
        validatePalettes()
        if (lightness.size == 1) {
            val value = lightness[0]
            if (value == 0.0) return packColor(0, 0, 0)
            if (value == 1.0) return packColor(255, 255, 255)
            if (saturation.size == 1 && saturation[0] == 0.0) {
                val channel = grayscaleChannel(value)
                return packColor(channel, channel, channel)
            }
        }
        return withHSL { hue, saturation, lightness ->
            withRGBChannels(hue, saturation, lightness, ::packColor)
        }
    }

    private fun validatePalettes() {
        require(saturation.isNotEmpty()) { "saturation must contain at least one entry" }
        require(lightness.isNotEmpty()) { "lightness must contain at least one entry" }
        require(saturationPalette.validation.hasOnlyFiniteValues) { "saturation must contain only finite values" }
        require(lightnessPalette.validation.hasOnlyFiniteValues) { "lightness must contain only finite values" }
        require(saturationPalette.validation.hasOnlyUnitIntervalValues) { "saturation entries must be between 0.0 and 1.0" }
        require(lightnessPalette.validation.hasOnlyUnitIntervalValues) { "lightness entries must be between 0.0 and 1.0" }
    }

    private inline fun <T> withHSL(convert: (Double, Double, Double) -> T): T {
        val singleRange = hueRanges.singleOrNull()
        if (singleRange != null && singleRange.min == singleRange.max &&
            saturation.size == 1 && lightness.size == 1
        ) {
            return convert(singleRange.min.toDouble(), saturation[0], lightness[0])
        }
        val hash = rawHash
        val range = hueRanges[hashIndex(hash, hueRanges.size)]
        val hue = interpolateHue(hash, range.min, range.max)
        return withHashHSL(hash, lightness, saturation, hue, convert)
    }

    private val rawHash by lazy { bkdrHash(string) }
}

private fun packColor(red: Int, green: Int, blue: Int): Int =
    (0xff shl 24) or (red shl 16) or (green shl 8) or blue

private fun snapshotHueRange(minHue: Int, maxHue: Int): HueRangeSnapshot =
    if (minHue == DEFAULT_MIN_HUE && maxHue == DEFAULT_MAX_HUE) DEFAULT_HUE_RANGES
    else HueRangeSnapshot(Collections.singletonList(HueRange(minHue, maxHue)))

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

private val DEFAULT_PALETTE = copyPalette(listOf(0.35, 0.5, 0.65))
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

private class PaletteSnapshot(val values: List<Double>, val validation: PaletteValidation)

private fun preparePalette(values: List<Double>): PaletteSnapshot = when {
    values === DEFAULT_PALETTE.values -> DEFAULT_PALETTE
    values is PreparedPalette -> PaletteSnapshot(values, values.validation)
    else -> copyPalette(values)
}

private fun copyPalette(values: List<Double>): PaletteSnapshot {
    val prepared = PreparedPalette(values)
    return PaletteSnapshot(Collections.unmodifiableList(prepared), prepared.validation)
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
