package com.github.unhappychoice.colorhash

import java.util.Collections

/** An immutable snapshot of ordered RGB swatches. Copying takes O(n), and indexed access takes O(1). */
class PreparedRGBPalette(values: List<RGB>) : AbstractList<RGB>(), RandomAccess {
    override val size: Int
        get() = snapshot.size

    override fun get(index: Int): RGB = snapshot[index]

    private val snapshot = ArrayList(values)

    internal val cachedDistinctSwatches: List<RGB> by lazy {
        val swatches = deduplicate(reuseIfDistinct = true)
        if (swatches === this) this else Collections.unmodifiableList(swatches)
    }
}

internal fun List<RGB>.distinctSwatches(): List<RGB> =
    if (this is PreparedRGBPalette) cachedDistinctSwatches else deduplicate(reuseIfDistinct = false)

private fun List<RGB>.deduplicate(reuseIfDistinct: Boolean): List<RGB> {
    val seen = HashSet<RGB>()
    var distinct = if (reuseIfDistinct) null else ArrayList<RGB>()
    forEachIndexed { index, swatch ->
        if (seen.add(swatch)) {
            distinct?.add(swatch)
        } else if (distinct == null) {
            distinct = ArrayList(subList(0, index))
        }
    }
    return distinct ?: this
}
