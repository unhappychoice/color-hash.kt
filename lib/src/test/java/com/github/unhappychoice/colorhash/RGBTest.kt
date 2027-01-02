package com.github.unhappychoice.colorhash

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Test
import kotlin.math.pow

class RGBTest {

    @Test
    fun linearize_shouldMatchSrgbTransferFunctionForEveryChannelValue() {
        (0..255).forEach { channel ->
            val srgb = channel / 255.0
            val expected = if (srgb <= 0.04045) srgb / 12.92 else ((srgb + 0.055) / 1.055).pow(2.4)
            assertEquals(expected, linearize(channel), 0.0, "Channel $channel")
        }
    }

    @Test
    fun constructor_shouldRejectOutOfRangeChannels() {
        listOf(-1, 256).forEach { value ->
            assertInvalidChannel("red", value) { RGB(value, 0, 0) }
            assertInvalidChannel("green", value) { RGB(0, value, 0) }
            assertInvalidChannel("blue", value) { RGB(0, 0, value) }
        }
    }

    @Test
    fun copy_shouldRejectOutOfRangeChannels() {
        val rgb = RGB(0, 0, 0)
        listOf(-1, 256).forEach { value ->
            assertInvalidChannel("red", value) { rgb.copy(red = value) }
            assertInvalidChannel("green", value) { rgb.copy(green = value) }
            assertInvalidChannel("blue", value) { rgb.copy(blue = value) }
        }
    }

    @Test
    fun toHex_shouldReturn6DigitsForChannelBoundaries() {
        assertEquals("#000000", RGB(0, 0, 0).toHex())
        assertEquals("#ffffff", RGB(255, 255, 255).toHex())
    }

    @Test
    fun toHex_shouldReturnHexForRGB() {
        val hex = RGB(255, 64, 0).toHex()
        assertEquals("#ff4000", hex)
    }

    @Test
    fun toHex_shouldReturn6DigitsHexForSmallRGBValues() {
        val hex = RGB(1, 15, 16).toHex()
        assertEquals("#010f10", hex)
    }

    @Test
    fun toHex_shouldFormatEveryByteAsTwoLowercaseDigits() {
        (0..255).forEach { channel ->
            val digits = Integer.toHexString(channel).padStart(2, '0')
            assertEquals("#${digits.repeat(3)}", RGB(channel, channel, channel).toHex())
        }
    }

    private fun assertInvalidChannel(channel: String, value: Int, create: () -> RGB) {
        val error = assertThrows(IllegalArgumentException::class.java) { val _ = create() }
        assertEquals("$channel must be in 0..255: $value", error.message)
    }
}
