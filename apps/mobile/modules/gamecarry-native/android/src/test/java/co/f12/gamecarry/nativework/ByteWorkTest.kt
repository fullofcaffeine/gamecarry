package co.f12.gamecarry.nativework

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Exercise the production byte reader with the shared, independently generated vectors. */
class ByteWorkTest {
  @Test fun codecCases() {
    val cases = File(requireNotNull(System.getProperty("gamecarry.codecCases"))).readLines()
    assertTrue(cases.isNotEmpty())
    for (line in cases) {
      val fields = line.split('|')
      assertEquals(5, fields.size)
      val (name, method, limit, hex, expected) = fields
      require(hex.length % 2 == 0)
      val bytes = ByteArray(hex.length / 2) { hex.substring(2 * it, 2 * it + 2).toInt(16).toByte() }
      for (step in listOf(1, 257, 256 * 1024)) {
        for (keep in listOf(false, true)) {
          val reader = EntryReader(method.toInt(), limit.toLong(), keep)
          try {
            val actual = read(reader, bytes, step, keep)
            assertEquals("$name, step=$step, keep=$keep", expected, actual)
          } finally {
            reader.close()
          }
        }
      }
    }
  }

  private fun read(reader: EntryReader, bytes: ByteArray, step: Int, keep: Boolean): String {
    for (start in bytes.indices step step) {
      var state = reader.write(bytes.copyOfRange(start, minOf(bytes.size, start + step)))
      while (state == EntryReader.HAS_MORE) {
        val previous = reader.sizeBytes
        state = reader.resume()
        if (state == EntryReader.HAS_MORE) assertTrue(reader.sizeBytes > previous)
      }
      if (state == EntryReader.REFUSED) return "refused"
      assertEquals(EntryReader.NEEDS_INPUT, state)
    }
    val digest = reader.finish() ?: return "refused"
    if (keep) {
      val content = requireNotNull(reader.content)
      assertEquals(reader.sizeBytes, content.size.toLong())
      assertEquals(digest, ByteDigest.of(content.inputStream()))
    } else {
      assertNull(reader.content)
    }
    return "${reader.sizeBytes} $digest ${reader.crc32}"
  }

  @Test fun textDigestUsesStrictUtf8() {
    assertNull(ByteDigest.ofText("\uD800"))
    assertNull(ByteDigest.ofText("\uDC00"))
    val text = "Größe 世界 🧱\u0000"
    assertEquals(ByteDigest.of(text.byteInputStream()), ByteDigest.ofText(text))
  }
}
