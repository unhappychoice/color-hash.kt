package com.github.unhappychoice.colorhash

/** An immutable snapshot of ordered RGB swatches. Copying takes O(n), and indexed access takes O(1). */
class PreparedRGBPalette(values: List<RGB>) : AbstractList<RGB>(), RandomAccess {
    override val size: Int
        get() = snapshot.size

    override fun get(index: Int): RGB = snapshot[index]

    private val snapshot = ArrayList(values)

    internal val distinctSwatches: List<RGB> by lazy { snapshot.distinctSwatches() }
}

internal fun List<RGB>.distinctSwatches(): List<RGB> {
    val seen = HashSet<RGB>()
    return filter(seen::add)
}
