package com.github.unhappychoice.colorhash

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNotEquals
import org.junit.jupiter.api.Assertions.assertSame
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class ColorHashTest {

    @Test
    fun conversions_renderWithoutAndroidFrameworkCalls() {
        val hash = ColorHash("color hash")
        val expected = 0xffb9c587.toInt()
        assertEquals(RGB(185, 197, 135), hash.toRGB())
        assertEquals("#b9c587", hash.toHexString())
        assertEquals(expected, hash.string.toColor())
        assertEquals(expected, hash.toHSL().toColor())
        assertEquals(expected, hash.toRGB().toColor())
        assertEquals(expected, hash.toColor())
        assertEquals(expected, hash.toColorPair().background)
        assertEquals(expected, hash.toRGB().toColorPair().background)
    }

    @Test
    fun bkdrHash_distinguishesLeadingNullCharacters() {
        val inputs = listOf("", "\u0000", "alice", "\u0000alice", "\u0000\u0000alice")
        assertEquals(inputs.size, inputs.map(::bkdrHash).toSet().size)
    }

    @Test
    fun bkdrHash_distinguishesLeadingNullCharactersFromSohPrefixedInputs() {
        (1..3).forEach { nullCount ->
            val input = "\u0000".repeat(nullCount) + "alice"
            assertNotEquals(bkdrHash(input), bkdrHash("\u0001$input"), "Leading NUL count: $nullCount")
        }
    }

    @Test
    fun bkdrHash_preservesAsciiHashesWithoutLeadingNullCharacters() {
        assertEquals(120L, bkdrHash(""))
        assertEquals(3_774_254_249_460L, bkdrHash("alice"))
        assertEquals(1_664_737L, bkdrHash("a\u0000"))
        assertEquals(665_836_876_150_271L, bkdrHash("\u0001\u0000alice"))
    }

    @Test
    fun bkdrHash_preventsAdjacentUtf16CodeUnitsFromCancelling() {
        val pairs = listOf(
            "café" to "cagf",
            "ĀȀ" to "āŽ",
            "🌈" to "🚅",
            "a\u0083" to "b\u0000"
        )

        pairs.forEach { (first, second) ->
            assertNotEquals(bkdrHash(first), bkdrHash(second), "$first and $second")
        }
    }

    @Test
    fun bkdrHash_isDeterministicForUnicodeInput() {
        val input = "café 色🌈".repeat(8)
        val expected = bkdrHash(input)

        repeat(3) { assertEquals(expected, bkdrHash(input)) }
    }

    @Test
    fun bkdrHash_preservesTrailingDigitsWhenReducingOnFinalStep() {
        val ids = (0..9).map { "account-$it" }
        val hashes = ids.map(::bkdrHash)

        assertEquals(ids.size, hashes.toSet().size)
        assertEquals(hashes, ids.map(::bkdrHash))
    }

    @Test
    fun conversions_distinguishSequentialAccountIds() {
        val hashes = (0..9).map { ColorHash("account-$it") }
        val palette = List(10) { RGB(it, 0, 0) }

        assertTrue(hashes.map { it.toHSL() }.toSet().size > 1)
        assertTrue(hashes.map { it.toRGB(palette) }.toSet().size > 1)
    }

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
    fun conversions_shouldReportWhichPaletteIsEmpty() {
        mapOf(
            "saturation" to ColorHash("example", saturation = emptyList()),
            "lightness" to ColorHash("example", lightness = emptyList())
        ).forEach { (palette, colorHash) ->
            listOf(
                colorHash::toHSL,
                colorHash::toRGB,
                colorHash::toHexString,
                colorHash::toColor,
                colorHash::toColorPair
            ).forEach { convert ->
                val error = assertThrows(IllegalArgumentException::class.java, {
                    val _ = convert()
                }, convert.name)
                assertEquals("$palette must contain at least one entry", error.message, convert.name)
            }
        }
    }

    @Test
    fun toColorPair_shouldReportInvalidPaletteEntries() {
        listOf(
            ColorHash("example", saturation = listOf(Double.NaN)) to
                "saturation must contain only finite values",
            ColorHash("example", lightness = listOf(1.1)) to
                "lightness entries must be between 0.0 and 1.0"
        ).forEach { (colorHash, message) ->
            val error = assertThrows(IllegalArgumentException::class.java) { colorHash.toColorPair() }
            assertEquals(message, error.message)
        }
    }

    @Test
    fun toHexString_shouldRejectNonFiniteEntriesInEitherPalette() {
        listOf(Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY).forEach { invalid ->
            // The empty string selects index zero in both palettes.
            listOf(listOf(invalid), listOf(0.5, invalid)).forEach { entries ->
                mapOf(
                    "lightness" to ColorHash("", lightness = entries),
                    "saturation" to ColorHash("", saturation = entries)
                ).forEach { (palette, colorHash) ->
                    val context = "$palette = $entries"
                    val error = assertThrows(IllegalArgumentException::class.java, {
                        colorHash.toHexString()
                    }, context)
                    assertEquals("$palette must contain only finite values", error.message, context)
                }
            }
        }
    }

    @Test
    fun colorHash_sharesDefaultPaletteAcrossInstancesAndProperties() {
        val first = ColorHash("first")
        val second = ColorHash("second")

        assertSame(first.lightness, first.saturation)
        assertSame(first.lightness, second.lightness)
        assertSame(first.lightness, second.saturation)
    }

    @Test
    fun colorHash_sharesOneSnapshotWhenBothPalettesUseTheSameList() {
        val values = mutableListOf(0.2, 0.4, 0.6)
        val expected = ColorHash("avatar", values.toList(), values.toList())
        val hash = ColorHash("avatar", values, values)

        values.clear()

        assertSame(hash.lightness, hash.saturation)
        assertEquals(expected.toHSL(), hash.toHSL())
        assertEquals(expected.toRGB(), hash.toRGB())
    }

    @Test
    fun colorHash_reusesPreparedPalettesAcrossIds() {
        val lightness = PreparedPalette(listOf(0.2, 0.4, 0.6))
        val saturation = PreparedPalette(listOf(0.3, 0.7))

        listOf("", "a", "色🌈").forEach { id ->
            val colorHash = ColorHash(id, lightness, saturation)

            assertSame(lightness, colorHash.lightness)
            assertSame(saturation, colorHash.saturation)
            val expected = ColorHash(id, listOf(0.2, 0.4, 0.6), listOf(0.3, 0.7))
            assertEquals(expected.toHSL(), colorHash.toHSL())
            assertEquals(expected.toHexString(), colorHash.toHexString())
        }
    }

    @Test
    fun colorHash_preservesListSemanticsForPaletteViews() {
        val values = listOf(0.2, 0.4, 0.6)
        val view = ColorHash("template", lightness = values).lightness

        assertEquals(view, values)
        assertEquals(values.hashCode(), view.hashCode())
        assertEquals(values.toString(), view.toString())
    }

    @Test
    fun colorHash_reusesGetterSnapshotsAndValidationAcrossIds() {
        val lightness = mutableListOf(0.2, 0.4, 0.6)
        val saturation = mutableListOf(0.3, 0.7)
        val template = ColorHash("template", lightness, saturation)
        template.toHSL()
        lightness.clear()
        saturation[0] = Double.NaN

        listOf("", "a", "account").forEach { id ->
            val reused = ColorHash(id, template.lightness, template.saturation)
            val expected = ColorHash(id, listOf(0.2, 0.4, 0.6), listOf(0.3, 0.7))

            assertSame(template.lightness, reused.lightness)
            assertSame(template.saturation, reused.saturation)
            assertSame(template.lightnessSnapshot(), reused.lightnessSnapshot())
            assertSame(template.saturationSnapshot(), reused.saturationSnapshot())
            assertEquals(expected.toHSL(), reused.toHSL())
            assertEquals(expected.toColor(), reused.toColor())
        }
    }

    @Test
    fun conversions_preserveValidationOrderForOrdinaryAndPreparedPalettes() {
        val empty = emptyList<Double>()
        val nonFinite = listOf(1.5, Double.NaN)
        val outOfRange = listOf(0.5, 1.5)
        val belowRange = listOf(0.5, -0.1)
        val valid = listOf(0.5)
        val cases = listOf(
            Triple(empty, empty, "saturation must contain at least one entry"),
            Triple(empty, nonFinite, "lightness must contain at least one entry"),
            Triple(nonFinite, nonFinite, "saturation must contain only finite values"),
            Triple(nonFinite, outOfRange, "lightness must contain only finite values"),
            Triple(outOfRange, outOfRange, "saturation entries must be between 0.0 and 1.0"),
            Triple(listOf(0.0), empty, "saturation must contain at least one entry"),
            Triple(listOf(0.0), nonFinite, "saturation must contain only finite values"),
            Triple(listOf(1.0), belowRange, "saturation entries must be between 0.0 and 1.0"),
            Triple(outOfRange, valid, "lightness entries must be between 0.0 and 1.0")
        )

        cases.forEach { (lightness, saturation, message) ->
            val first = ColorHash("first", lightness, saturation)
            listOf(
                first,
                ColorHash("reused", first.lightness, first.saturation),
                ColorHash("second", PreparedPalette(lightness), PreparedPalette(saturation))
            ).forEach { hash ->
                assertEquals(message, assertThrows(IllegalArgumentException::class.java) { hash.toHSL() }.message)
                assertEquals(message, assertThrows(IllegalArgumentException::class.java) { hash.toRGB() }.message)
                assertEquals(message, assertThrows(IllegalArgumentException::class.java) { hash.toHexString() }.message)
                assertEquals(message, assertThrows(IllegalArgumentException::class.java) { hash.toColor() }.message)
                val pairError = assertThrows(IllegalArgumentException::class.java) { hash.toColorPair() }
                assertEquals(message, pairError.message)
            }
        }
    }

    @Test
    fun colorHash_usesPreparedPalettesAfterSourceMutation() {
        val lightness = mutableListOf(0.2, 0.4, 0.6)
        val saturation = mutableListOf(0.3, 0.7)
        val preparedLightness = PreparedPalette(lightness)
        val preparedSaturation = PreparedPalette(saturation)
        val expected = ColorHash("a", lightness, saturation).toHSL()

        lightness.clear()
        saturation[1] = 0.1

        assertEquals(expected, ColorHash("a", preparedLightness, preparedSaturation).toHSL())
    }

    @Test
    fun colorHash_rejectsMutationOfDefaultPalettes() {
        val colorHash = ColorHash("")

        assertThrows(UnsupportedOperationException::class.java) {
            (colorHash.lightness as MutableList<Double>)[0] = 0.1
        }
        assertThrows(UnsupportedOperationException::class.java) {
            (colorHash.saturation as MutableList<Double>)[0] = 0.2
        }
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnDefaultLightnessAndSaturation() {
        assertEquals(HSL(120 / 359.0 * 360, 0.35, 0.35), ColorHash("").toHSL())
    }

    @Test
    fun toHSL_matchesChangelogHueForAsciiInput() {
        assertEquals(334.93, ColorHash("(").toHSL().hue, 0.005)
    }

    @Test
    fun toHSL_mapsNonAsciiInputToExpectedColor() {
        assertEquals(HSL(238 / 359.0 * 360, 0.65, 0.5), ColorHash("色🌈").toHSL())
    }

    @Test
    fun toHSL_includesCharacterWhenAccumulatorIsReducedDuringTraversal() {
        assertEquals(HSL(214 / 359.0 * 360, 0.65, 0.65), ColorHash("aaaaaaaa").toHSL())
    }

    @Test
    fun toHSL_includesSuffixWhenAccumulatorIsReducedOnFinalStep() {
        assertEquals(HSL(151 / 359.0 * 360, 0.35, 0.65), ColorHash("aaaaaaa").toHSL())
    }

    @Test
    fun conversions_skipHashingWhenAllHSLComponentsAreFixed() {
        listOf("", "a".repeat(100_000)).forEach { input ->
            val colorHash = ColorHash(input, listOf(0.5), listOf(1.0), 120, 120)

            assertEquals(HSL(120.0, 1.0, 0.5), colorHash.toHSL())
            assertEquals(RGB(0, 255, 0), colorHash.toRGB())
            assertEquals("#00ff00", colorHash.toHexString())
            assertFalse(colorHash.isRawHashInitialized())
        }
    }

    @Test
    fun toHSL_validatesFixedPalettesBeforeConverting() {
        val invalidSaturation = ColorHash("", listOf(0.5), listOf(Double.NaN), 120, 120)
        val invalidLightness = ColorHash("", listOf(1.1), listOf(0.5), 120, 120)

        val saturationError = assertThrows(IllegalArgumentException::class.java) { invalidSaturation.toHSL() }
        val lightnessError = assertThrows(IllegalArgumentException::class.java) { invalidLightness.toHSL() }
        assertEquals("saturation must contain only finite values", saturationError.message)
        assertEquals("lightness entries must be between 0.0 and 1.0", lightnessError.message)
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnGivenLightnessAndSaturation() {
        val hsl = ColorHash("", listOf(0.5), listOf(0.5)).toHSL()
        assertEquals(0.5, hsl.saturation, 0.001)
        assertEquals(0.5, hsl.lightness, 0.001)
    }

    @Test
    fun toHSL_shouldReturnHashColorBasedOnGivenLightnessArrayAndSaturationArray() {
        val hsl = ColorHash("a", listOf(0.8, 1.0), listOf(0.7, 0.9)).toHSL()
        assertEquals(0.9, hsl.saturation, 0.001)
        assertEquals(1.0, hsl.lightness, 0.001)
    }

    @Test
    fun toHSL_shouldSpreadHueBucketsAcrossDefaultRange() {
        assertEquals(1.003, ColorHash("nw").toHSL().hue, 0.001)
        assertEquals(239.666, ColorHash("fo").toHSL().hue, 0.001)
        assertEquals(279.777, ColorHash("df").toHSL().hue, 0.001)
        assertEquals(358.997, ColorHash("bk").toHSL().hue, 0.001)
    }

    @Test
    fun toHSL_shouldSpreadHueBucketsAcrossCustomRange() {
        assertEquals(90.501, ColorHash("nw", minHue = 90, maxHue = 270).toHSL().hue, 0.001)
        assertEquals(269.499, ColorHash("bk", minHue = 90, maxHue = 270).toHSL().hue, 0.001)
    }

    @Test
    fun toHSL_interpolatesDescendingHueEndpointsDirectly() {
        assertEquals(299.331, ColorHash("nw", minHue = 300, maxHue = 60).toHSL().hue, 0.001)
        assertEquals(60.669, ColorHash("bk", minHue = 300, maxHue = 60).toHSL().hue, 0.001)
    }

    @Test
    fun toHSL_interpolatesAcrossTheFullIntHueRange() {
        val ascending = ColorHash("nw", minHue = Int.MIN_VALUE, maxHue = Int.MAX_VALUE)
        val descending = ColorHash("nw", minHue = Int.MAX_VALUE, maxHue = Int.MIN_VALUE)

        assertEquals(-2_135_519_950.799, ascending.toHSL().hue, 0.001)
        assertEquals(2_135_519_949.799, descending.toHSL().hue, 0.001)
    }

    @Test
    fun toRGB_wrapsHueAfterInterpolationAcrossZero() {
        val hash = ColorHash("bk", minHue = 300, maxHue = 420)
        val hsl = hash.toHSL()

        assertEquals(419.666, hsl.hue, 0.001)
        assertEquals(hsl.copy(hue = hsl.hue - 360).toRGB(), hash.toRGB())
    }

    @Test
    fun toHSL_shouldIncludeCharacterAfterHashExceedsThreshold() {
        assertNotEquals(ColorHash("abcdefgA").toHSL(), ColorHash("abcdefgz").toHSL())
    }

    @Test
    fun toHSL_shouldReturnSameColorForSameInput() {
        val input = "abcdefgA"
        assertEquals(ColorHash(input).toHSL(), ColorHash(input).toHSL())
    }

    @Test
    fun toHSL_shouldSelectNonFirstEntriesFromCustomPalettes() {
        val hsl = ColorHash(
            "a",
            lightness = listOf(0.2, 0.4, 0.6),
            saturation = listOf(0.3, 0.7)
        ).toHSL()

        assertEquals(0.7, hsl.saturation, 0.001)
        assertEquals(0.6, hsl.lightness, 0.001)
    }

    @Test
    fun conversions_usePaletteSnapshotsAfterComputingHash() {
        val lightness = mutableListOf(0.35, 0.5, 0.65)
        val saturation = mutableListOf(0.35, 0.5, 0.65)
        val colorHash = ColorHash("色🌈", lightness, saturation)
        val hue = 238 / 359.0 * 360
        val expected = HSL(hue, 0.65, 0.5)
        assertEquals(expected, colorHash.toHSL())

        lightness[1] = 0.4
        saturation[2] = 0.55
        saturation.removeAt(1)

        assertEquals(expected, colorHash.toHSL())
        assertEquals(expected.toRGB(), colorHash.toRGB())
        assertEquals(expected.toRGB().toHex(), colorHash.toHexString())
        assertEquals(HSL(hue, 0.55, 0.65), ColorHash("色🌈", lightness, saturation).toHSL())
    }

    @Test
    fun toHSL_usesPalettesCapturedBeforeFirstConversion() {
        val lightness = mutableListOf(0.2)
        val saturation = mutableListOf(0.3)
        val colorHash = ColorHash("", lightness, saturation)

        lightness.clear()
        saturation.clear()

        assertEquals(HSL(120 / 359.0 * 360, 0.3, 0.2), colorHash.toHSL())
    }

    @Test
    fun colorHash_rejectsMutationOfExplicitPalettes() {
        val colorHash = ColorHash("", mutableListOf(0.35), mutableListOf(0.65))
        val original = colorHash.toHSL()

        assertThrows(UnsupportedOperationException::class.java) {
            (colorHash.lightness as MutableList<Double>)[0] = 0.2
        }
        assertThrows(UnsupportedOperationException::class.java) {
            (colorHash.saturation as MutableList<Double>)[0] = 0.9
        }
        assertEquals(original, colorHash.toHSL())
    }

    @Test
    fun toHexString_shouldReturnHexString() {
        val hex = ColorHash("hex color").toHexString()
        assertEquals("#78623a", hex)
    }

    @Test
    fun toHexString_shouldMatchRgbConversionAcrossHueRanges() {
        listOf(
            ColorHash("色🌈"),
            ColorHash("a", listOf(0.2, 0.4, 0.6), listOf(0.3, 0.7), 300, 60),
            ColorHash("bk", PreparedPalette(listOf(0.2, 0.6)), PreparedPalette(listOf(0.7)), 300, 420),
            ColorHash("", listOf(0.5), listOf(1.0), -60, -60)
        ).forEach { colorHash ->
            val expected = colorHash.toRGB().toHex()
            repeat(2) { assertEquals(expected, colorHash.toHexString()) }
        }
    }

    @Test
    fun toHexString_shouldPreservePaddingAndRejectOutOfRangeLightness() {
        val padded = ColorHash("", lightness = listOf(0.02), saturation = listOf(0.0))
        val invalid = ColorHash("", lightness = listOf(1.5), saturation = listOf(0.0))

        assertEquals("#050505", padded.toHexString())
        assertThrows(IllegalArgumentException::class.java) { invalid.toHexString() }
    }

    @Test
    fun conversions_rejectOutOfRangeEntriesEvenWhenTheHashSkipsThem() {
        // The empty string selects index zero in both palettes.
        listOf(-0.5, 1.5).forEach { value ->
            val palette = listOf(0.5, value)
            mapOf(
                "lightness" to ColorHash("", lightness = palette),
                "saturation" to ColorHash("", saturation = palette)
            ).forEach { (name, colorHash) ->
                listOf(
                    colorHash::toHSL,
                    colorHash::toRGB,
                    colorHash::toHexString,
                    colorHash::toColor,
                    colorHash::toColorPair
                ).forEach { convert ->
                    val error = assertThrows(IllegalArgumentException::class.java, {
                        val _ = convert()
                    }, convert.name)
                    assertEquals("$name entries must be between 0.0 and 1.0", error.message, convert.name)
                }
            }
        }
    }

    @Test
    fun toHSL_acceptsBothEndpointsInBothPalettes() {
        listOf(0.0, 1.0).forEach { endpoint ->
            val palette = listOf(endpoint)
            val hsl = ColorHash("", lightness = palette, saturation = palette).toHSL()
            assertEquals(endpoint, hsl.saturation, 0.0)
            assertEquals(endpoint, hsl.lightness, 0.0)
        }
    }

    @Test
    fun toRGB_shouldReturnRGB() {
        val rgb = ColorHash("hex color").toRGB()
        assertEquals(RGB(120, 98, 58), rgb)
    }

    @Test
    fun toRGB_selectsSaturationWhenHueAndLightnessAreFixed() {
        val colors = listOf("a", "c").map { id ->
            ColorHash(
                id,
                lightness = listOf(0.5),
                saturation = listOf(0.0, 1.0),
                minHue = 0,
                maxHue = 0
            ).toRGB()
        }

        assertEquals(listOf(RGB(255, 0, 0), RGB(128, 128, 128)), colors)
    }

    @Test
    fun toRGB_shouldSelectCustomPaletteEntries() {
        val colorHash = ColorHash(
            "a",
            lightness = listOf(0.2, 0.4, 0.6),
            saturation = listOf(0.3, 0.7),
            minHue = -60,
            maxHue = 60
        )
        val expected = colorHash.toHSL().toRGB()

        repeat(2) { assertEquals(expected, colorHash.toRGB()) }
    }

    @Test
    fun toRGB_shouldWrapHueFromWideCustomRange() {
        val colorHash = ColorHash("bk", maxHue = 720)
        val hsl = colorHash.toHSL()
        assertEquals(717.994, hsl.hue, 0.001)
        assertEquals(hsl.copy(hue = hsl.hue - 360).toRGB(), colorHash.toRGB())
    }

    @Test
    fun toRGB_shouldWrapNegativeHue() {
        val hsl = HSL(-60.0, 1.0, 0.5)
        assertEquals(RGB(255, 0, 255), hsl.toRGB())
        assertEquals(hsl.copy(hue = 300.0).toRGB(), hsl.toRGB())
    }

    @Test
    fun toRGB_shouldWrapFullTurnHue() {
        assertEquals(RGB(255, 0, 0), HSL(360.0, 1.0, 0.5).toRGB())
    }
}
