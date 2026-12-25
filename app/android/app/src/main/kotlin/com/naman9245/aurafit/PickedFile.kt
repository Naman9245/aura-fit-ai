package com.naman9245.aurafit

import java.io.ByteArrayOutputStream
import java.io.InputStream

/**
 * Everything in [input], or null once there's more than [limit] bytes of it.
 * It stops there: a file can be any size, and doesn't always say how big it
 * is, so reading it whole to find out could use up the phone's memory.
 */
fun readUpTo(limit: Int, input: InputStream): ByteArray? {
    val read = ByteArrayOutputStream()
    val part = ByteArray(64 * 1024)
    while (true) {
        val count = input.read(part)
        if (count < 0) return read.toByteArray()
        if (count > limit - read.size()) return null
        read.write(part, 0, count)
    }
}
