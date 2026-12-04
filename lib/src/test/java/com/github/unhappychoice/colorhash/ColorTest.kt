package com.github.unhappychoice.colorhash

import android.graphics.Color
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ColorTest {
    @Test fun colorHashToColor_usesFixedHueAndSingleValuePalettes() {
        listOf("", "color hash").forEach { input ->
            val color = ColorHash(
                input,
                lightness = listOf(0.5),
                saturation = listOf(1.0),
                minHue = 120,
                maxHue = 120
            ).toColor()

            assertEquals("Packed color for [$input]", Color.rgb(0, 255, 0), color)
        }
    }

    @Test fun String_toColor_should_return_android_color() {
        val color = "color hash".toColor()
        assert(color == Color.rgb(120, 67, 58))
    }

    @Test fun stringToColor_matchesDefaultColorHash() {
        listOf("", "color hash", "色🌈").forEach { input ->
            assertEquals("Packed color for [$input]", ColorHash(input).toColor(), input.toColor())
        }
    }

    @Test fun ColorHash_toColor_should_return_android_color() {
        val color = ColorHash("color hash").toColor()
        assert(color == Color.rgb(120, 67, 58))
    }

    @Test fun toColorPair_usesBlackTextOnLightBackground() {
        val hash = ColorHash("color hash", lightness = listOf(0.8), saturation = listOf(0.0))
        assertEquals(ColorPair(Color.rgb(204, 204, 204), Color.BLACK), hash.toColorPair())
    }

    @Test fun toColorPair_usesWhiteTextOnDarkBackground() {
        val hash = ColorHash("color hash", lightness = listOf(0.01), saturation = listOf(0.5))
        assertEquals(ColorPair(hash.toColor(), Color.WHITE), hash.toColorPair())
    }

    @Test fun toColorPair_switchesTextColorAtTheContrastCrossover() {
        val below = ColorHash("avatar", lightness = listOf(117 / 255.0), saturation = listOf(0.0))
        val above = ColorHash("avatar", lightness = listOf(118 / 255.0), saturation = listOf(0.0))

        assertEquals(ColorPair(Color.rgb(117, 117, 117), Color.WHITE), below.toColorPair())
        assertEquals(ColorPair(Color.rgb(118, 118, 118), Color.BLACK), above.toColorPair())
    }

    @Test fun RGB_toColor_should_return_android_color() {
        val color = RGB(100, 100, 100).toColor()
        assert(color == Color.rgb(100, 100, 100))
    }

    @Test fun RGB_toColor_shouldPackChannelBoundaries() {
        assertEquals(0xff000000.toInt(), RGB(0, 0, 0).toColor())
        assertEquals(0xffffffff.toInt(), RGB(255, 255, 255).toColor())
    }

    @Test fun HSL_toColor_should_return_android_color() {
        val color = HSL(0.0, 1.0, 0.5).toColor()
        assertEquals(Color.rgb(255, 0, 0), color)
    }

    @Test fun HSL_toColor_should_match_conversion_through_RGB() {
        val hsl = HSL(120.0, 1.0, 0.75)
        assertEquals(hsl.toRGB().toColor(), hsl.toColor())
    }
}
