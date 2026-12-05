package com.github.unhappychoice.colorhash

import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class FixedPaletteTest {
    private val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))

    @Test
    fun toRGB_selectsExactSwatchesRegardlessOfLookupOrder() {
        val expected = listOf("" to palette[0], "b" to palette[1], "a" to palette[0], "色🌈" to palette[0])

        expected.forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
        expected.reversed().forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
    }

    @Test
    fun toRGB_reachesMultipleSwatchesForMultiplesOf131RegardlessOfLookupOrder() {
        val ids = listOf("", "a", "b", "色🌈")

        listOf(131, 262).forEach { size ->
            val swatches = List(size) { RGB(it % 256, it / 256, 0) }
            val selected = ids.associateWith { ColorHash(it).toRGB(swatches) }

            assertTrue("Expected more than two swatches for palette size $size", selected.values.toSet().size > 2)
            ids.reversed().forEach { id ->
                assertSame(selected.getValue(id), ColorHash(id).toRGB(swatches))
            }
        }
    }

    @Test
    fun toRGB_usesPaletteOrderIndependentlyOfHSLOptions() {
        val hash = ColorHash("a", lightness = emptyList(), saturation = emptyList(), minHue = 180)

        assertSame(palette[0], hash.toRGB(palette))
        assertSame(palette[2], hash.toRGB(palette.reversed()))
    }

    @Test
    fun toRGB_selectsTheOnlySwatchForDifferentIds() {
        val singleSwatch = listOf(palette[1])

        assertSame(palette[1], ColorHash("a").toRGB(singleSwatch))
        assertSame(palette[1], ColorHash("b").toRGB(singleSwatch))
    }

    @Test
    fun toRGB_rejectsAnEmptyFixedPalette() {
        assertThrows(IllegalArgumentException::class.java) {
            ColorHash("a").toRGB(emptyList())
        }
    }
}
