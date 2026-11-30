package com.github.unhappychoice.colorhash

import java.util.Collections

fun String.toColor() = ColorHash(this).toColor()

class ColorHash(
        val string: String,
        lightness: List<Double> = listOf(0.35, 0.5, 0.65),
        saturation: List<Double> = listOf(0.35, 0.5, 0.65),
        val minHue: Int = 0,
        val maxHue: Int = 360
) {
    val lightness: List<Double> = Collections.unmodifiableList(ArrayList(lightness))
    val saturation: List<Double> = Collections.unmodifiableList(ArrayList(saturation))

    companion object {
        val SEED = 131L
        val SEED2 = 137L
        val MAX_SAFE_LONG = 65745979961613L
    }

    fun toHSL(): HSL {
        var hash = rawHash

        val hue = ((hash % 359) / 1000f) * (maxHue - minHue) + minHue

        hash = (hash / 360).toLong()

        val sat = this.saturation[(hash % this.saturation.size).toInt()]

        hash = (hash / saturation.size).toLong()

        val light = this.lightness[(hash % this.lightness.size).toInt()]

        return HSL(hue.toDouble(), sat, light)
    }

    fun toRGB() = toHSL().toRGB()
    fun toHexString() = toRGB().toHex()
    fun toColor() = toRGB().toColor()

    private val rawHash by lazy { bkdrHash(string) }

    private fun bkdrHash(string: String): Long {
        val hash = string.fold(0L, ::hashStep)
        return hashStep(hash, 'x')
    }

    private fun hashStep(acc: Long, value: Char): Long = when {
        acc > MAX_SAFE_LONG -> acc / SEED2
        else -> acc * SEED + value.code.toLong()
    }
}
