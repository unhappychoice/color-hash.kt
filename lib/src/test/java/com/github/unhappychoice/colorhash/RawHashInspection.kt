package com.github.unhappychoice.colorhash

internal fun ColorHash.isRawHashInitialized(): Boolean {
    val field = ColorHash::class.java.getDeclaredField("rawHash\$delegate")
    field.isAccessible = true
    return (field.get(this) as Lazy<*>).isInitialized()
}
