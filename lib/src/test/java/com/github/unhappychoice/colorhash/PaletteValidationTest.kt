package com.github.unhappychoice.colorhash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PaletteValidationTest {
    @Test
    fun validation_scansValuesOnlyOnFirstAccessToEachCheck() {
        val values = CountingPalette()
        val validation = PaletteValidation(values)

        assertEquals(0, values.reads)
        repeat(3) { assertTrue(validation.hasOnlyFiniteValues) }
        assertEquals(values.size, values.reads)
        repeat(3) { assertTrue(validation.hasOnlyUnitIntervalValues) }
        assertEquals(2 * values.size, values.reads)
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
