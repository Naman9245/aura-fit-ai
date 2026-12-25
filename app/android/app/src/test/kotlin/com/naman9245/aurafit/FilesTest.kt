package com.naman9245.aurafit

import java.io.File
import java.io.InputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/** A file of [size] bytes that never says so, and counts what's read of it. */
private class Endless(private val size: Long) : InputStream() {
    var given = 0L

    override fun read(): Int = if (given++ < size) 7 else -1

    override fun read(b: ByteArray, off: Int, len: Int): Int {
        if (given >= size) return -1
        val count = minOf(len.toLong(), size - given).toInt()
        b.fill(7, off, off + count)
        given += count
        return count
    }

    override fun available() = 0
}

class PickedFileTest {
    private val limit = 200_000

    @Test
    fun `a file up to the limit is read whole`() {
        for (size in listOf(0, 1, limit - 1, limit)) {
            assertArrayEquals(ByteArray(size) { 7 }, readUpTo(limit, Endless(size.toLong())))
        }
    }

    @Test
    fun `one byte over is too much`() {
        assertNull(readUpTo(limit, Endless(limit + 1L)))
    }

    @Test
    fun `it stops at the limit, however much more there is`() {
        val huge = Endless(Long.MAX_VALUE)
        assertNull(readUpTo(limit, huge))
        assertTrue("read ${huge.given}", huge.given <= limit + 64 * 1024)
    }
}

class ExportFolderTest {
    @get:Rule
    val temp = TemporaryFolder()

    private val hour = 60L * 60 * 1000
    private var time = 1_800_000_000_000L
    private val folder by lazy { File(temp.root, "exports") }
    private val exports by lazy { ExportFolder(folder) { time } }

    private fun share(text: String, name: String = "diary.json"): File =
        exports.add(listOf(name to { it.writeText(text) })).single().also { it.setLastModified(time) }

    @Test
    fun `each share has a folder of its own`() {
        val first = share("one")
        val second = share("two")
        assertEquals("diary.json", first.name)
        assertEquals("one", first.readText())
        assertEquals("two", second.readText())
    }

    @Test
    fun `a name can't point out of the folder`() {
        val file = share("x", name = "../../databases/diary.json")
        assertTrue(file.canonicalPath.startsWith(folder.canonicalPath + File.separator))
    }

    @Test
    fun `a share has its hour, and is gone after it`() {
        val first = share("one")
        time += hour / 2
        val second = share("two")
        val told = mutableListOf<File>()
        time += hour / 2 - 1000
        exports.clear(hour, told::add)
        assertTrue(first.exists() && second.exists())
        time += 1000
        exports.clear(hour, told::add)
        assertFalse(first.exists() || first.parentFile!!.exists())
        assertEquals("two", second.readText())
        assertEquals(listOf(first), told)
    }

    @Test
    fun `clearing all leaves nothing, not even from an older app`() {
        val file = share("one")
        val old = File(folder, "aurafit_export.csv").apply { writeText("old") }
        exports.clear()
        assertFalse(file.exists() || old.exists())
        assertEquals(0, folder.list()!!.size)
    }

    @Test
    fun `a file from the future goes too, and an empty phone is fine`() {
        exports.clear()
        val file = share("one")
        time -= 24 * hour
        exports.clear(hour)
        assertFalse(file.exists())
    }
}
