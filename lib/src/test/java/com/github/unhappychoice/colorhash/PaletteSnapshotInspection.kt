package com.github.unhappychoice.colorhash

internal fun ColorHash.lightnessSnapshot(): Any = paletteSnapshot("lightnessPalette")

internal fun ColorHash.saturationSnapshot(): Any = paletteSnapshot("saturationPalette")

private fun ColorHash.paletteSnapshot(name: String): Any {
    val field = ColorHash::class.java.getDeclaredField(name)
    field.isAccessible = true
    return checkNotNull(field.get(this))
}
