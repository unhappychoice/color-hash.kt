package com.github.unhappychoice.example

import android.graphics.Color
import com.github.unhappychoice.colorhash.toColor
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ReadmeExampleTest {
    @Test fun readmeExample_returnsPackedAndroidColorInt() {
        assertEquals("some string".toColor(), color)
        assertEquals(255, Color.alpha(color2))
        assertEquals(255, Color.alpha(color))
    }
}
