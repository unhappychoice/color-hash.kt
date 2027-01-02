package com.github.unhappychoice.colorhash

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNotSame
import org.junit.jupiter.api.Assertions.assertSame
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class PaletteValidationTest {
    @Test
    fun colorHash_sharesValidationOnlyForIdenticalInputs() {
        val values = CountingPalette()
        val shared = ColorHash("avatar", values, values)
        assertEquals(values.size, values.reads)
        assertSame(shared.lightnessSnapshot(), shared.saturationSnapshot())

        val distinct = ColorHash("avatar", values, CountingPalette())
        assertNotSame(distinct.lightness, distinct.saturation)
        assertNotSame(distinct.lightnessSnapshot(), distinct.saturationSnapshot())
    }

    @Test
    fun validation_scansValuesOnceForBothChecks() {
        val values = CountingPalette()
        val validation = PaletteValidation(values)

        assertEquals(0, values.reads)
        repeat(3) { assertTrue(validation.hasOnlyFiniteValues) }
        assertEquals(values.size, values.reads)
        repeat(3) { assertTrue(validation.hasOnlyUnitIntervalValues) }
        assertEquals(values.size, values.reads)
    }

    @Test
    fun validation_checksFinitenessAfterFindingOutOfRangeValue() {
        val validation = PaletteValidation(listOf(1.5, Double.NaN))

        assertFalse(validation.hasOnlyUnitIntervalValues)
        assertFalse(validation.hasOnlyFiniteValues)
    }

    private class CountingPalette : AbstractList<Double>() {
        override val size = 256
        var reads = 0
            private set

        override fun get(index: Int): Double {
            reads++
            return 0.5
        }
    }
}
