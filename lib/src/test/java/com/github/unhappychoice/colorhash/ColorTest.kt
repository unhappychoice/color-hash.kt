package com.github.unhappychoice.colorhash

import android.graphics.Color
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ColorTest {
    @Test fun readmeExample_returnsPackedAndroidColorInt() {
        val color: Int = ColorHash(
            "some string",
            listOf(0.35, 0.5, 0.65),
            listOf(0.35, 0.5, 0.65),
            minHue = 0,
            maxHue = 360
        ).toColor()

        assertEquals("some string".toColor(), color)
        assertEquals(255, Color.alpha(color))
    }

    @Test fun String_toColor_should_return_android_color() {
        val color = "color hash".toColor()
        assert(color == Color.rgb(185, 224, 108))
    }

    @Test fun ColorHash_toColor_should_return_android_color() {
        val color = ColorHash("color hash").toColor()
        assert(color == Color.rgb(185, 224, 108))
    }

    @Test fun RGB_toColor_should_return_android_color() {
        val color = RGB(100, 100, 100).toColor()
        assert(color == Color.rgb(100, 100, 100))
    }

    @Test fun RGB_toColor_shouldPackChannelBoundaries() {
        assertEquals(0xff000000.toInt(), RGB(0, 0, 0).toColor())
        assertEquals(0xffffffff.toInt(), RGB(255, 255, 255).toColor())
    }

    @Test fun HSL_toColor_should_return_android_color() {
        val color = HSL(100.0, 100.0, 100.0).toColor()
        assert(color == Color.HSVToColor(floatArrayOf(100.0f,100.0f, 100.0f)))
    }
}
