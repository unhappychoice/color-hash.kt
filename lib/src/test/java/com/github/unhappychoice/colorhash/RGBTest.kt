package com.github.unhappychoice.colorhash

import org.junit.Assert.assertEquals
import org.junit.Test

class RGBTest {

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
            assertEquals("Channel $channel", "#$digits$digits$digits", RGB(channel, channel, channel).toHex())
        }
    }

    @Test
    fun toHex_shouldPreservePaddingAndFullWidthForOutOfRangeChannels() {
        val hex = RGB(-1, 256, 10).toHex()
        assertEquals("#0ffffffff1000a", hex)
        assertEquals("#0800000007fffffff00", RGB(Int.MIN_VALUE, Int.MAX_VALUE, 0).toHex())
    }
}
