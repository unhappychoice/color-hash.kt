package com.github.unhappychoice.example

import android.graphics.Color
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.toColor
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ReadmeExampleTest {
    @Test fun readmeExample_returnsPackedAndroidColorInt() {
        val color: Int = ColorHash(
            "some string",
            listOf(0.35, 0.5, 0.65),
            listOf(0.35, 0.5, 0.65),
            minHue = 0,
            maxHue = 360
        ).toColor()

        val color2: Int = "some hash string".toColor()

        assertEquals("some string".toColor(), color)
        assertEquals(255, Color.alpha(color2))
        assertEquals(255, Color.alpha(color))
    }
}
