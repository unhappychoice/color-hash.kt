package com.github.unhappychoice.colorhash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class HueRangeTest {
    @Test
    fun selectsFromEachRangeAndSkipsTheGaps() {
        val ranges = listOf(HueRange(20, 40), HueRange(190, 270))
        val hues = (0..255).map { ColorHash.withHueRanges("account-$it", ranges).toHSL().hue }

        assertTrue(hues.all { it in 20.0..40.0 || it in 190.0..270.0 })
        assertTrue(hues.filter { it in 20.0..40.0 }.distinct().size > 1)
        assertTrue(hues.filter { it in 190.0..270.0 }.distinct().size > 1)
    }

    @Test
    fun usesTheOrderedSnapshotAndKeepsSaturationAndLightness() {
        val ranges = mutableListOf(HueRange(20, 40), HueRange(190, 270))
        val lightness = listOf(0.2, 0.4, 0.6)
        val saturation = listOf(0.3, 0.7)
        val hash = ColorHash.withHueRanges("a", ranges, lightness, saturation)
        val expected = ColorHash.withHueRanges("a", ranges.toList(), lightness, saturation).toHSL()
        val reversed = ColorHash.withHueRanges("a", ranges.reversed(), lightness, saturation).toHSL()
        ranges.clear()

        assertTrue(expected.hue in 190.0..270.0)
        assertTrue(reversed.hue in 20.0..40.0)
        assertEquals(0.6, expected.lightness, 0.0)
        assertEquals(0.7, expected.saturation, 0.0)
        assertEquals(expected, hash.toHSL())
        assertEquals(expected.toRGB().toHex(), hash.toHexString())
    }

    @Test
    fun matchesTheLegacyConstructorForOneRange() {
        val hash = ColorHash.withHueRanges("bk", listOf(HueRange(300, 420)))
        val legacy = ColorHash("bk", minHue = 300, maxHue = 420)

        assertEquals(legacy.toHSL(), hash.toHSL())
        assertEquals(legacy.toHexString(), hash.toHexString())
    }

    @Test
    fun reportsAnEmptyHueRangeList() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            ColorHash.withHueRanges("account", emptyList())
        }
        assertEquals("hueRanges must contain at least one entry", error.message)
    }
}
