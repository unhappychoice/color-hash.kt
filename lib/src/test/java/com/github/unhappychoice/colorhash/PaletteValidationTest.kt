package com.github.unhappychoice.colorhash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class PaletteValidationTest {
    @Test
    fun colorHash_sharesValidationOnlyForIdenticalInputs() {
        val values = CountingPalette()
        val shared = ColorHash("avatar", values, values)
        assertEquals(values.size, values.reads)
        assertSame(shared.validation("lightnessValidation"), shared.validation("saturationValidation"))

        val distinct = ColorHash("avatar", values, CountingPalette())
        assertNotSame(distinct.lightness, distinct.saturation)
        assertNotSame(distinct.validation("lightnessValidation"), distinct.validation("saturationValidation"))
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

    private fun ColorHash.validation(name: String): PaletteValidation {
        val field = ColorHash::class.java.getDeclaredField(name)
        field.isAccessible = true
        return field.get(this) as PaletteValidation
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
