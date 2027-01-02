package com.github.unhappychoice.colorhash

import android.graphics.Color
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Test

class ColorPairTest {
    @Test
    fun copy_shouldAcceptOpaqueColors() {
        val pair = ColorPair(Color.BLACK, Color.WHITE)
        assertEquals(ColorPair(Color.RED, Color.BLUE), pair.copy(background = Color.RED, foreground = Color.BLUE))
    }

    @Test
    fun constructor_shouldRejectNonOpaqueColors() {
        listOf(Color.TRANSPARENT, 0xfe123456.toInt()).forEach { color ->
            assertInvalidColor("background", color) { ColorPair(color, Color.WHITE) }
            assertInvalidColor("foreground", color) { ColorPair(Color.BLACK, color) }
        }
    }

    @Test
    fun copy_shouldRejectNonOpaqueColors() {
        val pair = ColorPair(Color.BLACK, Color.WHITE)
        listOf(Color.TRANSPARENT, 0xfe123456.toInt()).forEach { color ->
            assertInvalidColor("background", color) { pair.copy(background = color) }
            assertInvalidColor("foreground", color) { pair.copy(foreground = color) }
        }
    }

    private fun assertInvalidColor(property: String, color: Int, create: () -> ColorPair) {
        val error = assertThrows(IllegalArgumentException::class.java) { val _ = create() }
        assertEquals("$property must be opaque: $color", error.message)
    }
}
