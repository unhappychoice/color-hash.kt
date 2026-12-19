package com.github.unhappychoice.colorhash

/** An immutable snapshot of ordered RGB swatches. Copying takes O(n), and indexed access takes O(1). */
class PreparedRGBPalette(values: List<RGB>) : AbstractList<RGB>(), RandomAccess {
    override val size: Int
        get() = snapshot.size

    override fun get(index: Int): RGB = snapshot[index]

    private val snapshot = ArrayList(values)

    internal val distinctSwatches: List<RGB> by lazy {
        val seen = HashSet<RGB>()
        val duplicate = snapshot.indexOfFirst { !seen.add(it) }
        if (duplicate == -1) return@lazy this

        val distinct = snapshot.subList(0, duplicate).toMutableList()
        snapshot.subList(duplicate + 1, size).filterTo(distinct, seen::add)
    }
}

internal fun List<RGB>.distinctSwatches(): List<RGB> {
    val seen = HashSet<RGB>()
    return filter(seen::add)
}
