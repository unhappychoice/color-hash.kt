package com.github.unhappychoice.colorhash

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class AvailableSwatchesTest {
    @Test
    fun takeFrom_skipsTheStartForASingleSwatch() {
        assertEquals(listOf(0), callsPerAssignment(size = 1, assignmentCount = 1))
    }

    @Test
    fun takeFrom_skipsOnlyTheLastStartForAFullBatch() {
        assertEquals(listOf(1, 1, 1, 0), callsPerAssignment(size = 4, assignmentCount = 4))
    }

    @Test
    fun takeFrom_evaluatesEveryStartForPartialBatches() {
        assertEquals(listOf(1, 1, 1), callsPerAssignment(size = 4, assignmentCount = 3))
        assertEquals(listOf(1, 1, 1), callsPerAssignment(size = 64, assignmentCount = 3))
    }

    private fun callsPerAssignment(size: Int, assignmentCount: Int): List<Int> {
        val available = AvailableSwatches(size, assignmentCount)
        return List(assignmentCount) {
            var calls = 0
            available.takeFrom {
                calls++
                size - 1
            }
            calls
        }
    }
}
