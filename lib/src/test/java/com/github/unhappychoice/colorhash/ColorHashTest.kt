package com.github.unhappychoice.colorhash

import org.junit.Assert.assertEquals
import org.junit.Test

class ColorHashTest {

    @Test
    fun colorHash_hasDefaultProperties() {
        val colorHash = ColorHash("hash")
        assertEquals("hash", colorHash.string)
        assertEquals(listOf(0.35, 0.5, 0.65), colorHash.lightness)
        assertEquals(listOf(0.35, 0.5, 0.65), colorHash.saturation)
        assertEquals(0, colorHash.minHue)
        assertEquals(360, colorHash.maxHue)
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnDefaultLightnessAndSaturation() {
        assertEquals(HSL((120 / 1000f * 360).toDouble(), 0.35, 0.35), ColorHash("").toHSL())
    }

    @Test
    fun toHSL_preservesHashForNonAsciiInput() {
        assertEquals(HSL((218 / 1000f * 360).toDouble(), 0.5, 0.5), ColorHash("色🌈").toHSL())
    }

    @Test
    fun toHSL_preservesHashWhenAccumulatorIsReducedDuringTraversal() {
        assertEquals(HSL((113 / 1000f * 360).toDouble(), 0.65, 0.65), ColorHash("aaaaaaaa").toHSL())
    }

    @Test
    fun toHSL_preservesHashWhenAccumulatorIsReducedOnFinalStep() {
        assertEquals(HSL((200 / 1000f * 360).toDouble(), 0.35, 0.35), ColorHash("aaaaaaa").toHSL())
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnGivenLightnessAndSaturation() {
        val hsl = ColorHash("", listOf(0.5), listOf(0.5)).toHSL()
        assertEquals(0.5, hsl.saturation, 0.001)
        assertEquals(0.5, hsl.lightness, 0.001)
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnGivenLightnessArrayAndSaturationArray() {
        val hsl = ColorHash("", listOf(0.9, 1.0), listOf(0.9, 1.0)).toHSL()
        assertEquals(0.9, hsl.saturation, 0.001)
        assertEquals(0.9, hsl.lightness, 0.001)
    }

    @Test
    fun conversions_useCurrentPalettesAfterFirstConversion() {
        val lightness = mutableListOf(0.35, 0.5, 0.65)
        val saturation = mutableListOf(0.35, 0.5, 0.65)
        val colorHash = ColorHash("aaaaaaaa", lightness, saturation)
        val hue = (113 / 1000f * 360).toDouble()
        assertEquals(HSL(hue, 0.65, 0.65), colorHash.toHSL())

        lightness.subList(1, lightness.size).clear()
        saturation[2] = 0.8
        val expected = HSL(hue, 0.8, 0.35)
        assertEquals(expected.toRGB(), colorHash.toRGB())
        assertEquals(expected.toRGB().toHex(), colorHash.toHexString())

        saturation.subList(1, saturation.size).clear()
        assertEquals(HSL(hue, 0.35, 0.35), colorHash.toHSL())
    }

    @Test
    fun conversions_useCurrentPalettesAfterComputingHash() {
        val lightness = mutableListOf(0.35, 0.5, 0.65)
        val saturation = mutableListOf(0.35, 0.5, 0.65)
        val colorHash = ColorHash("色🌈", lightness, saturation)
        val hue = (218 / 1000f * 360).toDouble()
        assertEquals(HSL(hue, 0.5, 0.5), colorHash.toHSL())

        lightness[0] = 0.4
        saturation.removeAt(1)
        val expected = HSL(hue, 0.65, 0.4)
        assertEquals(expected, colorHash.toHSL())
        assertEquals(expected.toRGB(), colorHash.toRGB())
        assertEquals(expected.toRGB().toHex(), colorHash.toHexString())
    }

    @Test
    fun toHexString_shouldReturnHexString() {
        val hex = ColorHash("hex color").toHexString()
        assertEquals("#c5b587", hex)
    }

    @Test
    fun toRGB_shouldReturnRGB() {
        val rgb = ColorHash("hex color").toRGB()
        assertEquals(RGB(197, 181, 135), rgb)
    }
}
