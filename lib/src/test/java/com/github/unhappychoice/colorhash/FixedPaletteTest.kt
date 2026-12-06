package com.github.unhappychoice.colorhash

import java.util.LinkedList
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Test

class FixedPaletteTest {
    private val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))

    @Test
    fun toRGB_selectsTheSameSwatchesFromAPreparedLinkedList() {
        val source = LinkedList(List(8_552) { index -> RGB(index / 256, index % 256, 0) })
        val prepared = PreparedRGBPalette(source)
        val hash = ColorHash("a")

        repeat(2) { assertSame(source[4_275], hash.toRGB(prepared)) }
        listOf("", "b", "色🌈").map { ColorHash(it) }.forEach { otherHash ->
            assertSame(otherHash.toRGB(source), otherHash.toRGB(prepared))
        }
    }

    @Test
    fun toRGB_usesCurrentListContentsAndPreservesThePreparedSnapshot() {
        val source = LinkedList(palette)
        val prepared = PreparedRGBPalette(source)
        val hash = ColorHash("a")

        assertSame(palette[2], hash.toRGB(source))
        source[2] = palette[0]
        assertSame(palette[0], hash.toRGB(source))
        source.removeLast()
        assertSame(palette[1], hash.toRGB(source))
        assertSame(palette[2], hash.toRGB(prepared))
    }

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
