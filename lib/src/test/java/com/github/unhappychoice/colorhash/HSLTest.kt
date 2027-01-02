package com.github.unhappychoice.colorhash

import java.math.BigDecimal
import java.math.RoundingMode
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Test

class HSLTest {

    @Test
    fun conversions_shouldRejectInvalidSaturationAndLightness() {
        val invalidValues = listOf(Double.NaN, Double.NEGATIVE_INFINITY, Double.POSITIVE_INFINITY, -0.5, 1.5)
        invalidValues.forEach { value ->
            assertInvalidComponent("saturation", value, HSL(0.0, value, 0.5))
            assertInvalidComponent("lightness", value, HSL(0.0, 0.0, value))
            assertInvalidComponent("lightness", value, HSL(0.0, 1.0, value))
        }
    }

    @Test
    fun conversions_shouldRejectNonFiniteHues() {
        listOf(HSL::toRGB, HSL::toColor).forEach { convert ->
            listOf(Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY).forEach { hue ->
                listOf(0.0, 1.0).forEach { saturation ->
                    val error = assertThrows(IllegalArgumentException::class.java, {
                        val _ = convert(HSL(hue, saturation, 0.5))
                    }, convert.name)
                    assertEquals("hue must be finite: $hue", error.message)
                }
            }
        }
    }

    @Test
    fun conversions_shouldRoundFullySaturatedIntegerHues() {
        repeat(60) { degree ->
            val rising = Math.round(degree * 4.25).toInt()
            val falling = Math.round((60 - degree) * 4.25).toInt()
            val colors = listOf(
                RGB(255, rising, 0), RGB(falling, 255, 0), RGB(0, 255, rising),
                RGB(0, falling, 255), RGB(rising, 0, 255), RGB(255, 0, falling)
            )
            colors.forEachIndexed { sector, expected ->
                assertSaturatedColor(60.0 * sector + degree, expected)
            }
        }
    }

    @Test
    fun conversions_shouldRoundHalfSaturatedIntegerHuesAndHalfStepNeighborsAcrossTurns() {
        listOf(-360.0, 0.0, 720.0).forEach { turn ->
            repeat(360) { degree ->
                val hue = turn + degree
                assertHalfSaturatedColor(hue)
                // Each sector has six non-midpoint ties and one midpoint tie.
                if (degree % 60 in 6..54 step 8) {
                    assertHalfSaturatedColor(Math.nextDown(hue))
                    assertHalfSaturatedColor(Math.nextUp(hue))
                }
            }
        }
    }

    @Test
    fun conversions_shouldRoundHalfLightnessInterpolationAcrossTurns() {
        repeat(360) { degree ->
            listOf(-360.0, 0.0, 720.0).forEach { turn ->
                assertHalfLightnessColor(turn + degree, 0.8)
            }
        }
    }

    @Test
    fun conversions_shouldRoundHalfLightnessInterpolationAroundEveryHalfStep() {
        (1..59).forEach { distance ->
            val scale = 17 * kotlin.math.abs(distance - 30)
            if (scale == 0) return@forEach
            (0..scale step 4).forEach { numerator ->
                val boundary = numerator.toDouble() / scale
                val neighbors = listOf(Math.nextDown(boundary), boundary, Math.nextUp(boundary))
                neighbors.filter { it in 0.0..1.0 }.forEach { saturation ->
                    assertHalfLightnessColor(distance.toDouble(), saturation)
                    assertHalfLightnessColor(240.0 - distance, saturation)
                }
            }
        }
    }

    @Test
    fun conversions_shouldRoundFullySaturatedQuarterLightnessTiesAcrossTurns() {
        listOf(-360.0, 0.0, 720.0).forEach { turn ->
            repeat(360) { degree ->
                val hue = turn + degree
                listOf(Math.nextDown(hue), hue, Math.nextUp(hue)).forEach { sample ->
                    assertEighthStepColor(HSL(sample, 1.0, 0.25), 0)
                    assertEighthStepColor(HSL(sample, 1.0, 0.75), 1020)
                }
            }
        }
    }

    @Test
    fun conversions_shouldDistinguishQuarterLightnessTiesFromNearbyInputs() {
        assertColor(HSL(52.0, Math.nextDown(1.0), 0.25), RGB(127, 110, 0))
        assertColor(HSL(56.0, Math.nextDown(1.0), 0.75), RGB(255, 246, 128))
        assertSaturatedColor(4.0, RGB(127, 8, 0), Math.nextDown(0.25))
        assertSaturatedColor(4.0, RGB(128, 9, 0), Math.nextUp(0.25))
        assertSaturatedColor(8.0, RGB(255, 144, 127), Math.nextDown(0.75))
        assertSaturatedColor(8.0, RGB(255, 145, 128), Math.nextUp(0.75))
    }

    @Test
    fun conversions_shouldRoundFullySaturatedEndpointsAroundHalfSteps() {
        listOf(Math.nextDown(0.25), 0.25, Math.nextUp(0.25)).forEach { lightness ->
            val q = if (lightness < 0.25) 127 else 128
            assertSaturatedColor(11.0, RGB(q, 23, 0), lightness)
            assertSaturatedColor(60.0, RGB(q, q, 0), lightness)
        }
        listOf(Math.nextDown(0.75), 0.75, Math.nextUp(0.75)).forEach { lightness ->
            val p = if (lightness < 0.75) 127 else 128
            assertSaturatedColor(11.0, RGB(255, 151, p), lightness)
            assertSaturatedColor(120.0, RGB(p, 255, p), lightness)
        }
    }

    @Test
    fun conversions_shouldRoundPartiallySaturatedEndpointsAroundHalfSteps() {
        // These adjacent saturations straddle the 25.5 and 229.5 channel thresholds.
        assertColor(HSL(0.0, 0.6, 0.25), RGB(102, 26, 26))
        assertColor(HSL(0.0, Math.nextUp(0.6), 0.25), RGB(102, 25, 25))
        assertColor(HSL(0.0, 0.6, 0.75), RGB(229, 153, 153))
        assertColor(HSL(0.0, Math.nextUp(0.6), 0.75), RGB(230, 153, 153))
    }

    @Test
    fun conversions_shouldRoundInterpolationSeparatelyFromQuarterLightnessEndpoints() {
        assertColor(HSL(40.0, 0.6, 0.25), RGB(102, 76, 26))
        assertColor(HSL(40.0, Math.nextUp(0.6), 0.25), RGB(102, 77, 25))
        assertColor(HSL(20.0, 0.6, 0.75), RGB(229, 179, 153))
        assertColor(HSL(20.0, Math.nextUp(0.6), 0.75), RGB(230, 178, 153))
    }

    @Test
    fun conversions_shouldRoundQuarterLightnessEndpointsAroundEveryHalfStep() {
        // The lower and upper endpoints alternate at odd multiples of 1/255.
        (1..255 step 2).forEach { numerator ->
            val boundary = numerator / 255.0
            val neighbors = listOf(Math.nextDown(boundary), boundary, Math.nextUp(boundary))
            neighbors.filter { it <= 1.0 }.forEach { saturation ->
                listOf(0.25, 0.75).forEach { lightness ->
                    assertEndpoints(saturation, Math.nextDown(lightness))
                    assertEndpoints(saturation, lightness)
                    assertEndpoints(saturation, Math.nextUp(lightness))
                }
            }
        }
    }

    @Test
    fun conversions_shouldRoundHalfLightnessEndpointsAroundEveryHalfStep() {
        (0..254 step 2).forEach { threshold ->
            val boundary = threshold / 255.0
            val neighbors = listOf(Math.nextDown(boundary), boundary, Math.nextUp(boundary))
            neighbors.filter { it >= 0.0 }.forEach { saturation ->
                assertEndpoints(saturation, 0.5)
            }
        }
    }

    @Test
    fun conversions_shouldRoundHalfSaturationEndpointsAroundEveryHalfStep() {
        // The 3L / 2 thresholds include all L / 2 thresholds. Mirror them above half lightness.
        (1..381 step 2).forEach { numerator ->
            listOf(numerator / 765.0, (765 - numerator) / 765.0).forEach { boundary ->
                listOf(Math.nextDown(boundary), boundary, Math.nextUp(boundary)).forEach { lightness ->
                    assertEndpoints(0.5, lightness)
                }
            }
        }
    }

    @Test
    fun conversions_shouldDistinguishHalfSaturationEndpointsFromNearbyInterpolation() {
        assertColor(HSL(0.0, 0.5, 0.2), RGB(77, 26, 26))
        assertColor(HSL(0.0, 0.5, 0.8), RGB(230, 179, 179))
        assertColor(HSL(Math.nextDown(60.0), 0.5, 0.2), RGB(77, 76, 26))
        assertColor(HSL(Math.nextUp(60.0), 0.5, 0.2), RGB(76, 77, 26))
        assertColor(HSL(Math.nextUp(60.0), 0.5, 0.8), RGB(229, 230, 179))
    }

    @Test
    fun conversions_shouldDistinguishSaturatedEndpointsFromNearbyInterpolation() {
        assertSaturatedColor(Math.nextDown(60.0), RGB(128, 127, 0), 0.25)
        assertSaturatedColor(Math.nextUp(60.0), RGB(127, 128, 0), 0.25)
    }

    @Test
    fun conversions_shouldRoundFullySaturatedHalfStepsAndTheirNeighborsAcrossTurns() {
        listOf(-360.0, 0.0, 720.0).forEach { turn ->
            val rising = turn + 2.0
            val falling = turn + 118.0
            assertSaturatedColor(Math.nextDown(rising), RGB(255, 8, 0))
            assertSaturatedColor(rising, RGB(255, 9, 0))
            assertSaturatedColor(Math.nextUp(rising), RGB(255, 9, 0))
            assertSaturatedColor(Math.nextDown(falling), RGB(9, 255, 0))
            assertSaturatedColor(falling, RGB(9, 255, 0))
            assertSaturatedColor(Math.nextUp(falling), RGB(8, 255, 0))
        }
    }

    @Test
    fun toRGB_shouldRoundSectorMidpointsAndTheirNeighborsAcrossTurns() {
        listOf(-720.0, -360.0, 0.0, 720.0).forEach { turn ->
            assertMidpoint(turn + 30.0, 127, 128) { RGB(255, it, 0) }
            assertMidpoint(turn + 90.0, 128, 127) { RGB(it, 255, 0) }
            assertMidpoint(turn + 150.0, 127, 128) { RGB(0, 255, it) }
            assertMidpoint(turn + 210.0, 128, 127) { RGB(0, it, 255) }
            assertMidpoint(turn + 270.0, 127, 128) { RGB(it, 0, 255) }
            assertMidpoint(turn + 330.0, 128, 127) { RGB(255, 0, it) }
        }
    }

    @Test
    fun toRGB_shouldFormatRoundedHalfIntensityAsHex() {
        assertEquals("#00ff80", HSL(150.0, 1.0, 0.5).toRGB().toHex())
    }

    @Test
    fun toRGB_shouldRoundMultipleChannelsNearHalfSteps() {
        assertEquals(RGB(230, 25, 25), HSL(0.0, 0.8, 0.5).toRGB())
    }

    @Test
    fun toRGB_shouldRoundConstantEndpointsAcrossTurns() {
        listOf(11.0, 731.0, -709.0).forEach { hue ->
            assertEquals(RGB(230, 63, 25), HSL(hue, 0.8, 0.5).toRGB(), "Hue $hue")
        }
    }

    @Test
    fun toRGB_shouldRoundSectorBoundariesAndTheirNeighborsAcrossTurns() {
        listOf(-720.0, -360.0, 0.0, 720.0).forEach { turn ->
            val red = RGB(230, 25, 25)
            // The neighbors of zero are too close to change the rounded endpoint.
            if (turn == 0.0) assertBoundary(turn, red, red, red)
            else assertBoundary(turn, RGB(230, 25, 26), red, RGB(230, 26, 25))
            assertBoundary(turn + 60.0, RGB(230, 229, 25), RGB(230, 230, 25), RGB(229, 230, 25))
            assertBoundary(turn + 120.0, RGB(26, 230, 25), RGB(25, 230, 25), RGB(25, 230, 26))
            assertBoundary(turn + 180.0, RGB(25, 230, 229), RGB(25, 230, 230), RGB(25, 229, 230))
            assertBoundary(turn + 240.0, RGB(25, 26, 230), RGB(25, 25, 230), RGB(26, 25, 230))
            assertBoundary(turn + 300.0, RGB(229, 25, 230), RGB(230, 25, 230), RGB(230, 25, 229))
        }
    }

    @Test
    fun toRGB_shouldRoundExactInterpolationTieUpAndFormatAsHex() {
        val rgb = HSL(22.0, 0.75, 0.125).toRGB()
        assertEquals(RGB(56, 26, 8), rgb)
        assertEquals("#381a08", rgb.toHex())
        assertEquals(RGB(26, 56, 8), HSL(98.0, 0.75, 0.125).toRGB())
    }

    @Test
    fun toRGB_shouldRoundAdjacentValuesOnBothSidesOfInterpolationTies() {
        assertEquals(RGB(56, 25, 8), HSL(Math.nextDown(22.0), 0.75, 0.125).toRGB())
        assertEquals(RGB(56, 26, 8), HSL(Math.nextUp(22.0), 0.75, 0.125).toRGB())
        assertEquals(RGB(26, 56, 8), HSL(Math.nextDown(98.0), 0.75, 0.125).toRGB())
        assertEquals(RGB(25, 56, 8), HSL(Math.nextUp(98.0), 0.75, 0.125).toRGB())
    }

    @Test
    fun toRGB_shouldUseOnlyLightnessWhenSaturationIsZero() {
        mapOf(
            0.0 to RGB(0, 0, 0),
            0.25 to RGB(64, 64, 64),
            0.3 to RGB(76, 76, 76),
            0.5 to RGB(128, 128, 128),
            0.75 to RGB(191, 191, 191),
            1.0 to RGB(255, 255, 255)
        ).forEach { (lightness, expected) ->
            listOf(0.0, 120.0, 240.0).forEach { hue ->
                assertEquals(expected, HSL(hue, 0.0, lightness).toRGB(), "Hue $hue, lightness $lightness")
            }
        }
    }

    @Test
    fun toRGB_shouldRoundGrayscaleExactlyAroundEveryHalfStep() {
        repeat(255) { lower ->
            val boundary = (lower + 0.5) / 255
            listOf(Math.nextDown(boundary), boundary, Math.nextUp(boundary)).forEach { lightness ->
                val gray = roundedChannel(BigDecimal(lightness))
                val expected = RGB(gray, gray, gray)
                val fixed = ColorHash("gray", listOf(lightness), listOf(0.0))
                assertEquals(expected, HSL(120.0, 0.0, lightness).toRGB(), "HSL lightness $lightness")
                assertEquals(expected, fixed.toRGB(), "Fixed lightness $lightness")
            }
        }
    }

    @Test
    fun toRGB_shouldReturnCorrectRGB_case1() {
        val rgb = HSL(0.0, 1.0, 0.5).toRGB()
        assertEquals(RGB(255, 0, 0), rgb)
    }

    @Test
    fun toRGB_shouldReturnCorrectRGB_case2() {
        val rgb = HSL(120.0, 1.0, 0.75).toRGB()
        assertEquals(RGB(128, 255, 128), rgb)
    }

    @Test
    fun toRGB_shouldReturnCorrectRGB_case3() {
        val rgb = HSL(240.0, 1.0, 0.25).toRGB()
        assertEquals(RGB(0, 0, 128), rgb)
    }

    @Test
    fun toRGB_shouldReturnCorrectRGB_case4() {
        val rgb = HSL(330.0, 1.0, 0.75).toRGB()
        assertEquals(RGB(255, 128, 191), rgb)
    }

    @Test
    fun toRGB_shouldWrapChannelHueAtBothEnds() {
        val red = RGB(255, 128, 128)
        assertEquals(red, HSL(0.0, 1.0, 0.75).toRGB())
        assertEquals(red, HSL(360.0, 1.0, 0.75).toRGB())
    }

    private fun assertEndpoints(saturation: Double, lightness: Double) {
        val l = BigDecimal(lightness)
        val chroma = minOf(l, BigDecimal.ONE - l) * BigDecimal(saturation)
        val p = roundedChannel(l - chroma)
        val q = roundedChannel(l + chroma)
        assertColor(HSL(0.0, saturation, lightness), RGB(q, p, p))
        assertColor(HSL(30.0, saturation, lightness), RGB(q, roundedChannel(l), p))
        assertColor(HSL(60.0, saturation, lightness), RGB(q, q, p))
    }

    private fun assertHalfLightnessColor(hue: Double, saturation: Double) {
        val chroma = BigDecimal(saturation) * BigDecimal(0.5)
        val p = BigDecimal(0.5) - chroma
        val q = BigDecimal(0.5) + chroma
        fun channel(offset: Int): Int {
            val wrapped = (hue.toInt() + offset).mod(360)
            val distance = minOf(wrapped, 240 - wrapped).coerceIn(0, 60)
            val sum = p * (60 - distance).toBigDecimal() + q * distance.toBigDecimal()
            return (sum * 255.toBigDecimal()).divide(60.toBigDecimal(), 0, RoundingMode.HALF_UP).toInt()
        }
        assertColor(HSL(hue, saturation, 0.5), RGB(channel(120), channel(0), channel(-120)))
    }

    private fun assertHalfSaturatedColor(hue: Double) = assertEighthStepColor(HSL(hue, 0.5, 0.5), 510)

    private fun assertEighthStepColor(hsl: HSL, base: Int) {
        fun channel(offset: Int): Int {
            val turn = 360.toBigDecimal()
            val shifted = (BigDecimal(hsl.hue) + offset.toBigDecimal()).remainder(turn)
            val wrapped = if (shifted.signum() < 0) shifted + turn else shifted
            val distance = minOf(wrapped, 240.toBigDecimal() - wrapped)
                .coerceIn(BigDecimal.ZERO, 60.toBigDecimal())
            val scaled = base.toBigDecimal() + 17.toBigDecimal() * distance
            return scaled.divide(8.toBigDecimal(), 0, RoundingMode.HALF_UP).toInt()
        }
        assertColor(hsl, RGB(channel(120), channel(0), channel(-120)))
    }

    private fun assertSaturatedColor(hue: Double, expected: RGB, lightness: Double = 0.5) {
        assertColor(HSL(hue, 1.0, lightness), expected)
    }

    private fun roundedChannel(value: BigDecimal): Int =
        (value * 255.toBigDecimal()).setScale(0, RoundingMode.HALF_UP).toInt()

    private fun assertColor(hsl: HSL, expected: RGB) {
        assertEquals(expected, hsl.toRGB(), "$hsl")
        assertEquals(expected.toColor(), hsl.toColor(), "$hsl")
    }

    private fun assertBoundary(hue: Double, below: RGB, at: RGB, above: RGB) {
        assertEquals(below, HSL(Math.nextDown(hue), 0.8, 0.5).toRGB(), "Below $hue")
        assertEquals(at, HSL(hue, 0.8, 0.5).toRGB(), "At $hue")
        assertEquals(above, HSL(Math.nextUp(hue), 0.8, 0.5).toRGB(), "Above $hue")
    }

    private fun assertMidpoint(hue: Double, below: Int, above: Int, rgb: (Int) -> RGB) {
        assertEquals(rgb(below), HSL(Math.nextDown(hue), 1.0, 0.5).toRGB(), "Below $hue")
        assertEquals(rgb(128), HSL(hue, 1.0, 0.5).toRGB(), "At $hue")
        assertEquals(rgb(above), HSL(Math.nextUp(hue), 1.0, 0.5).toRGB(), "Above $hue")
    }

    private fun assertInvalidComponent(component: String, value: Double, hsl: HSL) {
        val expected = "$component must be between 0.0 and 1.0: $value"
        assertEquals(expected, assertThrows(IllegalArgumentException::class.java) { hsl.toRGB() }.message)
        assertEquals(expected, assertThrows(IllegalArgumentException::class.java) { hsl.toColor() }.message)
    }
}
