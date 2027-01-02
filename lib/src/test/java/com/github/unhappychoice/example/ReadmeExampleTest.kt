package com.github.unhappychoice.example

import android.graphics.Color
import com.github.unhappychoice.colorhash.toColor
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.extension.ExtendWith
import org.robolectric.junit.jupiter.RobolectricExtension

@ExtendWith(RobolectricExtension::class)
class ReadmeExampleTest {
    @Test fun readmeExample_returnsPackedAndroidColorInt() {
        assertEquals("some string".toColor(), color)
        assertEquals(255, Color.alpha(color2))
        assertEquals(255, Color.alpha(color))
    }
}
