package com.github.unhappychoice.colorhash

import android.graphics.Color

data class RGB(val red: Int, val green: Int, val blue: Int) {
    init {
        require(red in 0..255) { "red must be in 0..255: $red" }
        require(green in 0..255) { "green must be in 0..255: $green" }
        require(blue in 0..255) { "blue must be in 0..255: $blue" }
    }

    fun toHex(): String {
        return "#" + listOf(red, green, blue)
                .reversed()
                .map {
                    when {
                        it < 16 -> "0${Integer.toHexString(it.toInt())}"
                        else -> Integer.toHexString(it.toInt())
                    }
                }.reduce { s, acc -> acc + s }
    }

    fun toColor(): Int = Color.rgb(red, green, blue)
}
