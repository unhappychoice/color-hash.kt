package com.github.unhappychoice.colorhash

internal class PaletteValidation(values: List<Double>) {
    val hasOnlyFiniteValues: Boolean
        get() = result.hasOnlyFiniteValues

    val hasOnlyUnitIntervalValues: Boolean
        get() = result.hasOnlyUnitIntervalValues

    private val result by lazy { validate(values) }

    private fun validate(values: List<Double>): Result {
        var hasOnlyUnitIntervalValues = true
        values.forEach { value ->
            if (!value.isFinite()) return Result(false, false)
            if (value !in 0.0..1.0) hasOnlyUnitIntervalValues = false
        }
        return Result(true, hasOnlyUnitIntervalValues)
    }

    private data class Result(
        val hasOnlyFiniteValues: Boolean,
        val hasOnlyUnitIntervalValues: Boolean
    )
}
