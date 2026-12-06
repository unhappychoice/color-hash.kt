package com.github.unhappychoice.colorhash

internal class PaletteValidation(values: List<Double>) {
    val hasOnlyFiniteValues by lazy { values.all { it.isFinite() } }
    val hasOnlyUnitIntervalValues by lazy { values.all { it in 0.0..1.0 } }
}
