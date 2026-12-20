package com.github.unhappychoice.colorhash

internal fun packColor(red: Int, green: Int, blue: Int): Int =
    (0xff shl 24) or (red shl 16) or (green shl 8) or blue

internal inline fun <T> Int.withChannels(convert: (Int, Int, Int) -> T): T =
    convert((this ushr 16) and 0xff, (this ushr 8) and 0xff, this and 0xff)
