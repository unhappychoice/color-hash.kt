package com.github.unhappychoice.colorhash

/** An immutable snapshot of ordered RGB swatches. Copying takes O(n), and indexed access takes O(1). */
class PreparedRGBPalette(values: List<RGB>) : AbstractList<RGB>(), RandomAccess {
    override val size: Int
        get() = snapshot.size

    override fun get(index: Int): RGB = snapshot[index]

    private val snapshot = ArrayList(values)

    internal val cachedDistinctSwatches by lazy { collectDistinctSwatches(reuseIfDistinct = true) }
}

internal fun List<RGB>.distinctSwatches(): List<RGB> =
    if (this is PreparedRGBPalette) cachedDistinctSwatches else collectDistinctSwatches()

private fun List<RGB>.collectDistinctSwatches(reuseIfDistinct: Boolean = false): List<RGB> {
    val seen = HashSet<RGB>()
    var distinct = if (reuseIfDistinct) null else mutableListOf<RGB>()
    forEachIndexed { index, swatch ->
        if (seen.add(swatch)) {
            distinct?.add(swatch)
        } else if (distinct == null) {
            distinct = subList(0, index).toMutableList()
        }
    }
    return distinct ?: this
}
