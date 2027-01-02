package com.github.unhappychoice.colorhash

import android.graphics.Color
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import org.robolectric.junit.jupiter.RobolectricExtension

@ExtendWith(RobolectricExtension::class)
class ColorTest {
    @Test fun renderedConversions_reuseTheLazyColorAcrossOutputFormats() {
        val field = ColorHash::class.java.getDeclaredField("renderedColor\$delegate")
        field.isAccessible = true
        val swatch = RGB(1, 2, 3)
        val default = ColorHash("avatar")
        listOf(
            default to default.toHSL().toRGB(),
            ColorHash("avatar", listOf(0.5), listOf(0.8), 0, 0) to RGB(230, 25, 25),
            ColorHash("avatar", listOf(0.5), listOf(0.0)) to RGB(128, 128, 128)
        ).forEach { (hash, expected) ->
            val cached = field.get(hash) as Lazy<*>
            assertEquals(swatch, hash.toRGB(listOf(swatch)))
            assertFalse(cached.isInitialized())
            repeat(2) {
                assertEquals(expected.toHex(), hash.toHexString())
                assertTrue(cached.isInitialized())
                assertEquals(expected.toColor(), cached.value)
                assertEquals(expected, hash.toRGB())
                assertEquals(expected.toColor(), hash.toColor())
                assertEquals(expected.toColorPair(), hash.toColorPair())
                assertEquals(swatch, hash.toRGB(listOf(swatch)))
            }
            assertEquals(hash === default, hash.isRawHashInitialized())
        }
    }

    @Test fun multipleHueRanges_wrapHueForAllColorConversions() {
        val ranges = listOf(HueRange(300, 420), HueRange(120, 120))
        val hash = ColorHash.withHueRanges("bk", ranges)
        val hsl = hash.toHSL()

        assertTrue(hsl.hue in 360.0..420.0)
        val rgb = hsl.copy(hue = hsl.hue - 360).toRGB()
        assertEquals(rgb, hash.toRGB())
        assertEquals(rgb.toHex(), hash.toHexString())
        assertEquals(rgb.toColor(), hash.toColor())
        assertEquals(rgb.toColorPair(), hash.toColorPair())
        assertEquals(120.0, ColorHash.withHueRanges("b", ranges).toHSL().hue, 0.0)
    }

    @Test fun renderedConversions_skipHashingWithSingletonEndpointLightness() {
        val input = "a".repeat(100_000)
        val expectedHSL = ColorHash(input).toHSL()
        listOf(
            Triple(0.0, 0, ColorPair(Color.BLACK, Color.WHITE)),
            Triple(-0.0, 0, ColorPair(Color.BLACK, Color.WHITE)),
            Triple(1.0, 255, ColorPair(Color.WHITE, Color.BLACK))
        ).forEach { (endpoint, channel, pair) ->
            listOf(listOf(endpoint), PreparedPalette(listOf(endpoint))).forEach { palette ->
                val hash = ColorHash(input, lightness = palette)

                assertEquals(RGB(channel, channel, channel), hash.toRGB())
                assertEquals(if (channel == 0) "#000000" else "#ffffff", hash.toHexString())
                assertEquals(pair.background, hash.toColor())
                assertEquals(pair, hash.toColorPair())
                assertFalse(hash.isRawHashInitialized())

                assertEquals(expectedHSL.copy(lightness = endpoint), hash.toHSL())
                assertTrue(hash.isRawHashInitialized())
            }
        }
    }

    @Test fun renderedConversions_skipHashingWithFixedGrayscalePalettes() {
        val input = "a".repeat(100_000)
        val expectedHue = ColorHash(input).toHSL().hue
        val background = Color.rgb(128, 128, 128)

        listOf(0.0, -0.0).forEach { saturation ->
            val hash = ColorHash(input, lightness = listOf(0.5), saturation = listOf(saturation))

            assertEquals(RGB(128, 128, 128), hash.toRGB())
            assertEquals("#808080", hash.toHexString())
            assertEquals(background, hash.toColor())
            assertEquals(ColorPair(background, Color.BLACK), hash.toColorPair())
            assertFalse(hash.isRawHashInitialized())

            assertEquals(HSL(expectedHue, saturation, 0.5), hash.toHSL())
            assertTrue(hash.isRawHashInitialized())
        }
    }

    @Test fun renderedConversions_matchHSLNearGrayscaleRoundingBoundaries() {
        val rawHashDelegate = ColorHash::class.java.getDeclaredField("rawHash\$delegate")
        rawHashDelegate.isAccessible = true
        listOf(0.3 to "#4c4c4c", Math.nextUp(0.3) to "#4d4d4d", 0.5 to "#808080").forEach { (lightness, hex) ->
            val hash = ColorHash("a", lightness = listOf(lightness), saturation = listOf(0.0))
            val rgb = hash.toRGB()
            val color = hash.toColor()
            val pair = hash.toColorPair()
            assertEquals(hex, hash.toHexString())
            assertFalse((rawHashDelegate.get(hash) as Lazy<*>).isInitialized())

            val expected = hash.toHSL().toRGB()
            assertEquals(hex, expected.toHex())
            assertEquals(expected, rgb)
            assertEquals(expected.toColor(), color)
            assertEquals(expected.toColorPair(), pair)
        }
    }

    @Test fun packedConversions_skipHashingWhenAllHSLComponentsAreFixed() {
        listOf("", "a".repeat(100_000)).forEach { input ->
            val colorHash = ColorHash(
                input,
                lightness = listOf(0.5),
                saturation = listOf(1.0),
                minHue = 120,
                maxHue = 120
            )
            val background = Color.rgb(0, 255, 0)

            assertEquals(background, colorHash.toColor())
            assertEquals(ColorPair(background, Color.BLACK), colorHash.toColorPair())
            assertFalse(colorHash.isRawHashInitialized())
        }
    }

    @Test fun colorHashToColor_matchesRGBWithCustomPalettesAndHueRanges() {
        val lightness = listOf(0.2, 0.4, 0.6)
        val saturation = listOf(0.3, 0.7)
        listOf(90 to 270, 300 to 60, -720 to 720).forEach { (minHue, maxHue) ->
            listOf("", "a", "色🌈").forEach { input ->
                val hash = ColorHash(input, lightness, saturation, minHue, maxHue)
                val expected = hash.toRGB().toColor()
                repeat(2) {
                    assertEquals(expected, hash.toColor(), "Packed color for [$input] in $minHue..$maxHue")
                }
            }
        }
    }

    @Test fun String_toColor_should_return_android_color() {
        val color = "color hash".toColor()
        assertEquals(Color.rgb(185, 197, 135), color)
    }

    @Test fun stringToColor_matchesDefaultConversionResults() {
        mapOf(
            "" to RGB(58, 120, 58),
            "color hash" to RGB(185, 197, 135),
            "hex color" to RGB(120, 98, 58),
            "色🌈" to RGB(45, 48, 210)
        ).forEach { (input, rgb) ->
            val expected = Color.rgb(rgb.red, rgb.green, rgb.blue)
            val hash = ColorHash(input)
            assertEquals(rgb, hash.toRGB(), "RGB for [$input]")
            assertEquals(expected, hash.toHSL().toColor(), "HSL color for [$input]")
            assertEquals(expected, rgb.toColor(), "RGB color for [$input]")
            assertEquals(expected, hash.toColor(), "ColorHash color for [$input]")
            assertEquals(expected, input.toColor(), "Shortcut color for [$input]")
            assertEquals(expected, hash.toColorPair().background, "Hash background for [$input]")
            assertEquals(expected, rgb.toColorPair().background, "RGB background for [$input]")
        }
    }

    @Test fun ColorHash_toColor_should_return_android_color() {
        val color = ColorHash("color hash").toColor()
        assertEquals(Color.rgb(185, 197, 135), color)
    }

    @Test fun toColorPair_matchesRgbConversionAcrossPalettesAndHueRanges() {
        val lightness = PreparedPalette(listOf(0.0, 0.6, 1.0))
        val saturation = PreparedPalette(listOf(0.0, 0.7, 1.0))
        listOf("", "a", "色🌈").forEach { input ->
            listOf(
                ColorHash(input),
                ColorHash(input, lightness, saturation, minHue = 300, maxHue = 60),
                ColorHash(input, lightness, saturation, minHue = -720, maxHue = 720)
            ).forEach { hash ->
                val expected = hash.toRGB().toColorPair()
                repeat(2) {
                    assertEquals(expected, hash.toColorPair(), "Color pair for [$input] in ${hash.minHue}..${hash.maxHue}")
                }
            }
        }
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
        listOf(117 to Color.WHITE, 118 to Color.BLACK).forEach { (channel, foreground) ->
            val hash = ColorHash("avatar", lightness = listOf(channel / 255.0), saturation = listOf(0.0))
            assertPackedConversions(hash, ColorPair(Color.rgb(channel, channel, channel), foreground))
        }
    }

    @Test fun toColorPair_weightsRgbChannelsWhenChoosingTextColor() {
        listOf(
            0 to ColorPair(Color.rgb(255, 0, 0), Color.BLACK),
            120 to ColorPair(Color.rgb(0, 255, 0), Color.BLACK),
            240 to ColorPair(Color.rgb(0, 0, 255), Color.WHITE)
        ).forEach { (hue, expected) ->
            val hash = ColorHash("", listOf(0.5), listOf(1.0), minHue = hue, maxHue = hue)

            assertPackedConversions(hash, expected)
        }
    }

    @Test fun fixedPaletteSwatchToColorPair_preservesBackgroundAndSelectsTextColor() {
        val hash = ColorHash("account-42", lightness = listOf(0.0))
        listOf(
            RGB(255, 255, 255) to ColorPair(Color.WHITE, Color.BLACK),
            RGB(0, 0, 0) to ColorPair(Color.BLACK, Color.WHITE),
            RGB(26, 115, 232) to ColorPair(Color.rgb(26, 115, 232), Color.BLACK)
        ).forEach { (swatch, expected) ->
            assertEquals(expected, hash.toRGB(listOf(swatch)).toColorPair())
        }
    }

    @Test fun RGB_toColor_should_return_android_color() {
        val color = RGB(100, 100, 100).toColor()
        assert(color == Color.rgb(100, 100, 100))
    }

    @Test fun RGB_toColor_shouldPackChannelBoundaries() {
        assertEquals(0xff000000.toInt(), RGB(0, 0, 0).toColor())
        assertEquals(0xffffffff.toInt(), RGB(255, 255, 255).toColor())
    }

    @Test fun rgbToColorPair_preservesPackedBackgroundNearContrastCrossover() {
        listOf(
            RGB(117, 118, 117) to ColorPair(0xff757675.toInt(), Color.BLACK),
            RGB(118, 117, 118) to ColorPair(0xff767576.toInt(), Color.WHITE)
        ).forEach { (rgb, expected) ->
            assertEquals(expected, rgb.toColorPair(), rgb.toString())
        }
    }

    @Test fun HSL_toColor_should_return_android_color() {
        val color = HSL(0.0, 1.0, 0.5).toColor()
        assertEquals(Color.rgb(255, 0, 0), color)
    }

    @Test fun hslConversions_shouldAcceptSaturationAndLightnessEndpoints() {
        mapOf(
            HSL(0.0, 0.0, 0.5) to RGB(128, 128, 128),
            HSL(0.0, 1.0, 0.5) to RGB(255, 0, 0),
            HSL(0.0, 1.0, 0.0) to RGB(0, 0, 0),
            HSL(0.0, 1.0, 1.0) to RGB(255, 255, 255)
        ).forEach { (hsl, expected) ->
            assertEquals(expected, hsl.toRGB(), hsl.toString())
            assertEquals(Color.rgb(expected.red, expected.green, expected.blue), hsl.toColor(), hsl.toString())
        }
    }

    @Test fun HSL_toColor_should_match_conversion_through_RGB() {
        val hsl = HSL(120.0, 1.0, 0.75)
        assertEquals(hsl.toRGB().toColor(), hsl.toColor())
    }

    @Test fun HSL_toColor_shouldWrapHueAcrossMultipleTurns() {
        val expected = Color.rgb(0, 255, 128)
        assertEquals(expected, HSL(870.0, 1.0, 0.5).toColor())
        assertEquals(expected, HSL(-570.0, 1.0, 0.5).toColor())
    }

    private fun assertPackedConversions(hash: ColorHash, expected: ColorPair) {
        assertEquals(expected, hash.toColorPair())
        assertEquals(expected.background, hash.toColor())
        assertEquals(expected.background, hash.toHSL().toColor())
        val rgb = hash.toRGB()
        assertEquals(expected.background, rgb.toColor())
        assertEquals(expected, rgb.toColorPair())
    }
}
