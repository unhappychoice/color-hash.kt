package com.github.unhappychoice.colorhash

import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Test

class FixedPaletteTest {
    private val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))

    @Test
    fun toRGB_selectsExactSwatchesRegardlessOfLookupOrder() {
        val expected = listOf("" to palette[0], "b" to palette[1], "a" to palette[2], "色🌈" to palette[2])

        expected.forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
        expected.reversed().forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
    }

    @Test
    fun toRGB_usesPaletteOrderIndependentlyOfHSLOptions() {
        val invalid = listOf(Double.NaN)
        listOf(invalid, PreparedPalette(invalid)).forEach { entries ->
            val hash = ColorHash("a", lightness = entries, saturation = entries, minHue = 180)

            assertSame(palette[2], hash.toRGB(palette))
            assertSame(palette[0], hash.toRGB(palette.reversed()))
        }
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
