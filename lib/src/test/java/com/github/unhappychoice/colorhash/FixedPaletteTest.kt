package com.github.unhappychoice.colorhash

import java.util.Collections
import java.util.LinkedList
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertSame
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class FixedPaletteTest {
    private val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))

    @Test
    fun assignRGB_keepsTheFirstCopyOfTheOnlyDistinctSwatch() {
        val id = "z".repeat(100_000)
        val swatch = palette.first()
        val duplicates = listOf(swatch, swatch.copy())

        listOf(listOf(swatch), duplicates, PreparedRGBPalette(duplicates)).forEach { swatches ->
            val assigned = ColorHash.assignRGB(listOf(id, id), swatches)

            assertEquals(listOf(id), assigned.keys.toList())
            assertSame(swatch, assigned.getValue(id))
        }
    }

    @Test
    fun assignRGB_usesTheFinalIdsHashWhenSwatchesRemain() {
        val assigned = ColorHash.assignRGB(listOf("c", "a", "c"), palette)

        assertEquals(listOf("a" to palette[0], "c" to palette[2]), assigned.toList())
    }

    @Test
    fun assignRGB_resolvesCollisionsInNaturalStringOrder() {
        val ids = listOf("色🌈", "a", "")
        val expected = mapOf("" to palette[0], "a" to palette[1], "色🌈" to palette[2])

        assertEquals(expected, ColorHash.assignRGB(ids, palette))
        assertEquals(expected, ColorHash.assignRGB(ids.reversed(), palette))
        assertEquals(expected.keys.toList(), ColorHash.assignRGB(ids, palette).keys.toList())
    }

    @Test
    fun assignRGB_preservesAssignmentsAndKeyOrderForRepeatedIds() {
        val ids = List(4_096) { "customer-${it.toString().padStart(4, '0')}" }
        val swatches = List(ids.size) { RGB(it ushr 8, it and 255, 0) }
        val repeated = List(256) { ids.asReversed() }.asSequence().flatten().constrainOnce().asIterable()

        val expected = ColorHash.assignRGB(ids, swatches)
        val assigned = ColorHash.assignRGB(repeated, swatches)

        assertEquals(expected, assigned)
        assertEquals(ids, assigned.keys.toList())
    }

    @Test
    fun assignRGB_deduplicatesInputsAndWrapsAroundThePalette() {
        val swatches = palette.take(2)
        val ids = listOf("b", "a", "a")
        val withDuplicates = listOf(swatches[0], swatches[0].copy(), swatches[1])

        assertEquals(swatches[1], ColorHash("a").toRGB(swatches))
        assertEquals(swatches[1], ColorHash("b").toRGB(swatches))
        val assigned = ColorHash.assignRGB(ids, withDuplicates)
        assertEquals(mapOf("a" to swatches[1], "b" to swatches[0]), assigned)
        assertSame(swatches[0], assigned.getValue("b"))
    }

    @Test
    fun assignRGB_distinguishesFormerHashCollisionsAndKeepsFirstInstances() {
        val first = RGB(0, 31, 255)
        val second = RGB(1, 0, 255)
        val copy = first.copy()
        val source = listOf(first, copy, second)

        assertEquals(0x001fff, first.hashCode())
        assertEquals(0x0100ff, second.hashCode())
        assertEquals(first.hashCode(), copy.hashCode())
        listOf(source, PreparedRGBPalette(source)).forEach { swatches ->
            val assigned = ColorHash.assignRGB(listOf("b", "a"), swatches)
            assertSame(second, assigned.getValue("a"))
            assertSame(first, assigned.getValue("b"))
        }
    }

    @Test
    fun assignRGB_handlesAMillionCopiesOfOneSwatch() {
        val copies = Collections.nCopies(1_000_000, palette[0])

        assertSame(palette[0], ColorHash.assignRGB(listOf("a"), copies).getValue("a"))
    }

    @Test
    fun assignRGB_reusesThePreparedSnapshotWhenAllSwatchesAreDistinct() {
        val prepared: List<RGB> = PreparedRGBPalette(List(65_536) { RGB(it ushr 8, it and 255, 0) })

        assertEquals(prepared.size, prepared.mapTo(HashSet(), RGB::hashCode).size)
        listOf("a", "b").forEach { id ->
            ColorHash.assignRGB(listOf(id), prepared)
            assertSame(prepared, prepared.distinctSwatches())
        }
    }

    @Test
    fun assignRGB_preservesPreparedSwatchesAfterAnAttemptToClearTheCache() {
        val first = palette.first()
        val prepared = PreparedRGBPalette(listOf(first, first.copy()))
        val cached = prepared.distinctSwatches()

        assertThrows(UnsupportedOperationException::class.java) {
            (cached as MutableList<RGB>).clear()
        }

        assertSame(first, ColorHash.assignRGB(listOf("a"), prepared).getValue("a"))
        assertSame(cached, prepared.distinctSwatches())
    }

    @Test
    fun assignRGB_keepsFirstInstancesAndOrderInDuplicateHeavyPalettes() {
        val duplicates = palette.map { it.copy() }
        val prefix = listOf(palette[0], palette[1], duplicates[0], palette[2])
        val source = prefix + List(10_000) { duplicates[it % duplicates.size] }
        val prepared: List<RGB> = PreparedRGBPalette(source)
        val ids = listOf("色🌈", "a", "")

        listOf(source, prepared).forEach { swatches ->
            val assigned = ColorHash.assignRGB(ids, swatches)
            assertEquals(listOf("", "a", "色🌈"), assigned.keys.toList())
            assigned.values.forEachIndexed { index, swatch -> assertSame(palette[index], swatch) }
        }

        val cached = prepared.distinctSwatches()
        assertEquals(palette, cached)
        ColorHash.assignRGB(ids, prepared)
        assertSame(cached, prepared.distinctSwatches())
    }

    @Test
    fun collidingIds_reportsCountsWhenTheTargetIsUnreachable() {
        val error = assertThrows(AssertionError::class.java) {
            collidingIds(4, target = RGB(0, 1, 0))
        }

        assertEquals("Requested 4 colliding IDs but found 0 among 100000 candidates", error.message)
    }

    @Test
    fun assignRGB_preservesLinearProbeOrderForManyCollidingIds() {
        val swatches = collisionPalette
        val ids = collidingIds(swatches.size)
        // A full batch starting at the last swatch takes it first, then fills from index zero.
        val expected = ids.zip(listOf(swatches.last()) + swatches.dropLast(1))
        val assigned = ColorHash.assignRGB(ids.reversed() + ids.first(), listOf(swatches.first()) + swatches)

        assertEquals(expected, assigned.toList())
    }

    @Test
    fun assignRGB_reusesPreparedSwatchesForSmallBatchesWithWraparound() {
        val swatches = collisionPalette
        val first = swatches.first()
        val prepared = PreparedRGBPalette(listOf(first, first.copy()) + swatches.drop(1))
        val ids = collidingIds(4)

        (ids.chunked(2) + listOf(ids)).forEach { batch ->
            val expected = batch.zip(listOf(swatches.last()) + swatches)
            val assigned = ColorHash.assignRGB(batch.reversed() + batch.first(), prepared)

            assertEquals(expected, assigned.toList())
            assertSame(first, assigned.getValue(batch[1]))
        }
    }

    @Test
    fun assignRGB_reflectsEditsToOrdinaryMutableListsBetweenCalls() {
        val source = mutableListOf(palette[0], palette[0].copy(), palette[1])
        val ids = listOf("b", "a")

        assertEquals(listOf("a" to palette[1], "b" to palette[0]), ColorHash.assignRGB(ids, source).toList())

        source[0] = palette[1]
        source[2] = palette[1].copy()

        assertEquals(listOf("a" to palette[0], "b" to palette[1]), ColorHash.assignRGB(ids, source).toList())
    }

    @Test
    fun assignRGB_rejectsTooFewDistinctSwatches() {
        listOf(emptyList(), listOf(palette[0], palette[0].copy())).forEach { swatches ->
            val error = assertThrows(IllegalArgumentException::class.java) {
                ColorHash.assignRGB(listOf("a", "b"), swatches)
            }
            assertEquals("palette must contain at least one distinct swatch per distinct ID", error.message)
        }
    }

    @Test
    fun assignRGB_stopsReadingAtTheFirstExcessDistinctId() {
        var consumed = 0
        val ids = sequenceOf("a", "b", "c").onEach { consumed++ }.constrainOnce().asIterable()

        assertThrows(IllegalArgumentException::class.java) {
            ColorHash.assignRGB(ids, palette.take(1))
        }
        assertEquals(2, consumed)
    }

    @Test
    fun assignRGB_countsOnlyDistinctIdsAndSwatchesBeforeStopping() {
        var consumed = 0
        val ids = sequenceOf("a", "a", "b", "c").onEach { consumed++ }.asIterable()
        val swatches = PreparedRGBPalette(listOf(palette[0], palette[0].copy()))

        assertThrows(IllegalArgumentException::class.java) {
            ColorHash.assignRGB(ids, swatches)
        }
        assertEquals(3, consumed)
    }

    @Test
    fun assignRGB_returnsAnEmptyMapForNoIds() {
        assertTrue(ColorHash.assignRGB(emptyList(), emptyList()).isEmpty())
    }

    @Test
    fun assignRGB_doesNotReadSwatchesForNoIds() {
        val swatches = object : AbstractList<RGB>() {
            override val size: Int
                get() = throw AssertionError("Unexpected palette size access")

            override fun get(index: Int): RGB =
                throw AssertionError("Unexpected palette access at index $index")
        }

        assertTrue(ColorHash.assignRGB(emptyList(), swatches).isEmpty())
    }

    @Test
    fun toRGB_selectsTheSameSwatchesFromAPreparedLinkedList() {
        val source = LinkedList(List(8_552) { index -> RGB(index / 256, index % 256, 0) })
        val prepared = PreparedRGBPalette(source)
        val hash = ColorHash("a")

        repeat(2) { assertSame(source[4_375], hash.toRGB(prepared)) }
        listOf("", "b", "色🌈").map { ColorHash(it) }.forEach { otherHash ->
            assertSame(otherHash.toRGB(source), otherHash.toRGB(prepared))
        }
    }

    @Test
    fun toRGB_usesCurrentListContentsAndPreservesThePreparedSnapshot() {
        val source = LinkedList(palette)
        val prepared = PreparedRGBPalette(source)
        val hash = ColorHash("a")

        assertSame(palette[0], hash.toRGB(source))
        source[0] = palette[2]
        assertSame(palette[2], hash.toRGB(source))
        source.removeLast()
        assertSame(palette[1], hash.toRGB(source))
        assertSame(palette[0], hash.toRGB(prepared))
    }

    @Test
    fun toRGB_selectsExactSwatchesRegardlessOfLookupOrder() {
        val expected = listOf(
            "" to palette[0],
            "\u0000" to palette[2],
            "b" to palette[1],
            "a" to palette[0],
            "色🌈" to palette[0]
        )

        expected.forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
        expected.reversed().forEach { (id, swatch) -> assertSame(swatch, ColorHash(id).toRGB(palette)) }
        listOf(0.0, 1.0).forEach { endpoint ->
            expected.forEach { (id, swatch) ->
                val hash = ColorHash(id, lightness = listOf(endpoint))
                hash.toRGB()
                assertSame(swatch, hash.toRGB(palette))
            }
        }
    }

    @Test
    fun toRGB_selectsExactSwatchesWhenLongInputsRequireHashReduction() {
        val swatches = List(7) { RGB(it, 0, 0) }
        val prepared = PreparedRGBPalette(swatches)
        val expected = listOf("aaaaaaa" to swatches[5], "aaaaaaaa" to swatches[1])

        expected.forEach { (id, swatch) ->
            val hash = ColorHash(id)
            assertSame(swatch, hash.toRGB(swatches))
            assertSame(swatch, hash.toRGB(prepared))
        }
    }

    @Test
    fun toRGB_reachesMultipleSwatchesForMultiplesOf131RegardlessOfLookupOrder() {
        val ids = listOf("", "a", "b", "色🌈")

        listOf(131, 262).forEach { size ->
            val swatches = List(size) { RGB(it % 256, it / 256, 0) }
            val selected = ids.associateWith { ColorHash(it).toRGB(swatches) }

            assertTrue(selected.values.toSet().size > 2, "Expected more than two swatches for palette size $size")
            ids.reversed().forEach { id ->
                assertSame(selected.getValue(id), ColorHash(id).toRGB(swatches))
            }
        }
    }

    @Test
    fun toRGB_usesPaletteOrderIndependentlyOfHSLOptions() {
        val invalid = listOf(Double.NaN)
        listOf(invalid, PreparedPalette(invalid)).forEach { entries ->
            val hash = ColorHash("a", lightness = entries, saturation = entries, minHue = 180)

            assertSame(palette[0], hash.toRGB(palette))
            assertSame(palette[2], hash.toRGB(palette.reversed()))
        }
    }

    @Test
    fun toRGB_defersPreparedPaletteValidationUntilHSLConversion() {
        val entries = PreparedPalette(listOf(Double.NaN))
        val hash = ColorHash("a", saturation = entries)
        val field = PaletteValidation::class.java.getDeclaredField("result\$delegate")
        field.isAccessible = true
        val result = field.get(entries.validation) as Lazy<*>

        assertFalse(result.isInitialized())
        assertSame(palette[0], hash.toRGB(palette))
        assertFalse(result.isInitialized())
        val error = assertThrows(IllegalArgumentException::class.java) { hash.toHSL() }
        assertEquals("saturation must contain only finite values", error.message)
        assertTrue(result.isInitialized())
    }

    @Test
    fun toRGB_selectsTheOnlySwatchWithoutInitializingTheRawHash() {
        val singleSwatch = listOf(palette[1])

        listOf(singleSwatch, PreparedRGBPalette(singleSwatch)).forEach { swatches ->
            listOf("", "a", "a".repeat(100_000)).forEach { id ->
                val hash = ColorHash(id)

                assertSame(palette[1], hash.toRGB(swatches))
                assertFalse(hash.isRawHashInitialized())
            }
        }
    }

    @Test
    fun toRGB_reportsAnEmptyFixedPalette() {
        val hash = ColorHash("a")
        val empty = emptyList<RGB>()

        listOf(empty, PreparedRGBPalette(empty)).forEach { swatches ->
            val error = assertThrows(IllegalArgumentException::class.java) {
                hash.toRGB(swatches)
            }
            assertEquals("palette must contain at least one entry", error.message)
        }
    }

    private fun collidingIds(count: Int, target: RGB = collisionPalette.last()): List<String> {
        val limit = 100_000
        val ids = (0 until limit).asSequence()
            .map { "id-$it" }
            .filter { ColorHash(it).toRGB(collisionPalette) == target }
            .take(count)
            .sorted()
            .toList()
        if (ids.size != count) {
            throw AssertionError("Requested $count colliding IDs but found ${ids.size} among $limit candidates")
        }
        return ids
    }

    private companion object {
        val collisionPalette = List(256) { RGB(it, 0, 0) }
    }
}
