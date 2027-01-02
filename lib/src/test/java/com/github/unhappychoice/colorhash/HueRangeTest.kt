package com.github.unhappychoice.colorhash

import java.util.Collections
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertSame
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class HueRangeTest {
    @Test
    fun sharesTheImmutableDefaultRangeAcrossHashes() {
        val hash = ColorHash("hex color")
        val explicit = ColorHash("other", minHue = 0, maxHue = 360)

        assertSame(hash.hueRanges, ColorHash("account").hueRanges)
        assertSame(hash.hueRanges, explicit.hueRanges)
        assertEquals(listOf(HueRange(0, 360)), hash.hueRanges)
        assertThrows(UnsupportedOperationException::class.java) {
            (hash.hueRanges as MutableList<HueRange>)[0] = HueRange(30, 90)
        }
        assertEquals("#78623a", hash.toHexString())
    }

    @Test
    fun preservesCustomConstructorRanges() {
        val hash = ColorHash("account", minHue = 300, maxHue = 60)

        assertEquals(listOf(HueRange(0, 60)), ColorHash("account", maxHue = 60).hueRanges)
        assertEquals(listOf(HueRange(300, 360)), ColorHash("account", minHue = 300).hueRanges)
        assertEquals(listOf(HueRange(300, 60)), hash.hueRanges)
        assertThrows(UnsupportedOperationException::class.java) {
            (hash.hueRanges as MutableList<HueRange>)[0] = HueRange(0, 360)
        }
    }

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
        val configuredRanges = listOf(HueRange(190, 270), HueRange(20, 40), HueRange(190, 270))
        val ranges = configuredRanges.toMutableList()
        val lightness = listOf(0.2, 0.4, 0.6)
        val saturation = listOf(0.3, 0.7)
        val hash = ColorHash.withHueRanges("a", ranges, lightness, saturation)
        val expected = hash.toHSL()
        val reordered = ColorHash.withHueRanges("a", ranges.drop(1) + ranges.first(), lightness, saturation)
        ranges.clear()

        assertTrue(expected.hue in 190.0..270.0)
        assertTrue(reordered.toHSL().hue in 20.0..40.0)
        assertEquals(0.6, expected.lightness, 0.0)
        assertEquals(0.7, expected.saturation, 0.0)
        assertEquals(0, hash.minHue)
        assertEquals(360, hash.maxHue)
        assertEquals(configuredRanges, hash.hueRanges)
        assertThrows(UnsupportedOperationException::class.java) {
            (hash.hueRanges as MutableList<HueRange>).clear()
        }
        assertEquals(expected, hash.toHSL())
        assertEquals(expected.toRGB().toHex(), hash.toHexString())
    }

    @Test
    fun reusesTheOrderedSnapshotAcrossHashes() {
        val configuredRanges = List(128) { HueRange(it * 2, it * 2 + 1) }
        val ranges = configuredRanges.toMutableList()
        val snapshot = ColorHash.withHueRanges("account", Collections.unmodifiableList(ranges)).hueRanges
        ranges.reverse()

        assertEquals(configuredRanges, snapshot)
        (0..255).forEach {
            val id = "account-$it"
            val reused = ColorHash.withHueRanges(id, snapshot)
            val copied = ColorHash.withHueRanges(id, configuredRanges)

            assertSame(snapshot, reused.hueRanges)
            assertEquals(copied.toHSL(), reused.toHSL())
            assertEquals(copied.toHexString(), reused.toHexString())
        }
    }

    @Test
    fun matchesTheLegacyConstructorForOneRange() {
        val hash = ColorHash.withHueRanges("bk", listOf(HueRange(300, 420)))
        val legacy = ColorHash("bk", minHue = 300, maxHue = 420)

        assertEquals(300, hash.minHue)
        assertEquals(420, hash.maxHue)
        assertEquals(legacy.hueRanges, hash.hueRanges)
        assertEquals(legacy.toHSL(), hash.toHSL())
        assertEquals(legacy.toHexString(), hash.toHexString())
        assertSame(hash.hueRanges, ColorHash.withHueRanges("other", hash.hueRanges).hueRanges)
        assertSame(legacy.hueRanges, ColorHash.withHueRanges("other", legacy.hueRanges).hueRanges)
    }

    @Test
    fun skipsHashingForOneFixedRangeWithFixedPalettes() {
        val hash = ColorHash.withHueRanges("a", listOf(HueRange(120, 120)), listOf(0.5), listOf(1.0))

        assertEquals(HSL(120.0, 1.0, 0.5), hash.toHSL())
        assertEquals("#00ff00", hash.toHexString())
        assertFalse(hash.isRawHashInitialized())
    }

    @Test
    fun hashesToChooseBetweenFixedRangesWithFixedPalettes() {
        val ranges = listOf(HueRange(120, 120), HueRange(240, 240))
        val hues = listOf("", "a").map { id ->
            ColorHash.withHueRanges(id, ranges, listOf(0.5), listOf(1.0)).toHSL().hue
        }

        assertEquals(listOf(120.0, 240.0), hues)
    }

    @Test
    fun reportsAnEmptyHueRangeList() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            ColorHash.withHueRanges("account", emptyList())
        }
        assertEquals("hueRanges must contain at least one entry", error.message)
    }
}
