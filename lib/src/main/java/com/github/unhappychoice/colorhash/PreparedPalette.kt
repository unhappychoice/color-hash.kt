package com.github.unhappychoice.colorhash

/** An immutable snapshot of palette values that can be shared across color hashes. */
class PreparedPalette(values: List<Double>) : AbstractList<Double>(), RandomAccess {
    override val size: Int
        get() = snapshot.size

    override fun get(index: Int): Double = snapshot[index]

    private val snapshot = ArrayList(values)

    internal val validation = PaletteValidation(snapshot)
}
