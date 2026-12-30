package co.f12.gamecarry.nativework

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.security.MessageDigest
import java.util.zip.CRC32
import java.util.zip.DataFormatException
import java.util.zip.Inflater

// This file has no Android type, so the tests run on a computer.
// It has no rule about ZIP files or names. Those rules are in Haxe.

/** SHA-256 of a stream of blocks. */
class ByteDigest {
  private val digest = MessageDigest.getInstance("SHA-256")

  fun update(bytes: ByteArray, length: Int = bytes.size) = digest.update(bytes, 0, length)

  /** `sha256:` and 64 lowercase hex digits. Call it once. */
  fun finish(): String =
    digest.digest().joinToString("", "sha256:") { "%02x".format(it.toInt() and 0xff) }

  companion object {
    fun of(input: InputStream): String {
      val digest = ByteDigest()
      val block = ByteArray(BLOCK_BYTES)
      while (true) {
        val length = input.read(block)
        if (length < 0) return digest.finish()
        digest.update(block, length)
      }
    }

    /** `null` for a text that is not valid Unicode. */
    fun ofText(text: String): String? =
      try {
        val bytes = text.encodeToByteArray(throwOnInvalidSequence = true)
        ByteDigest().apply { update(bytes) }.finish()
      } catch (_: CharacterCodingException) {
        null
      }
  }
}

/**
 * Reads the content of one entry from its compressed bytes.
 *
 * `method` is 0 (stored) or 8 (DEFLATE). The memory does not grow with the
 * content, except for a kept content. The caller keeps only small ones.
 */
class EntryReader(method: Int, private val limitBytes: Long, keepContent: Boolean) {
  private val inflater = if (method == 0) null else Inflater(true)
  private val block = ByteArray(if (method == 0) 0 else BLOCK_BYTES)
  private val digest = ByteDigest()
  private val checksum = CRC32()
  private val kept = if (keepContent) ByteArrayOutputStream() else null

  var sizeBytes = 0L
    private set

  val crc32: Int
    get() = checksum.value.toInt()

  val content: ByteArray?
    get() = kept?.toByteArray()

  /** Call it once, after the last block. `null` when the DEFLATE data has no end. */
  fun finish(): String? = if (inflater == null || inflater.finished()) digest.finish() else null

  /** Gives the next block. Call it only at the start and after `NEEDS_INPUT`. */
  fun write(packed: ByteArray): Int {
    if (inflater == null) return if (accept(packed, packed.size)) NEEDS_INPUT else REFUSED
    if (inflater.finished()) return REFUSED
    inflater.setInput(packed)
    return resume()
  }

  /** Continues after `HAS_MORE`. A small block can become a very large content. */
  fun resume(): Int {
    val open = inflater ?: return REFUSED
    var budget = STEP_BYTES
    while (budget > 0) {
      val length =
        try {
          open.inflate(block)
        } catch (_: DataFormatException) {
          return REFUSED
        }
      if (!accept(block, length)) return REFUSED
      budget -= length
      when {
        length > 0 -> continue
        // Bytes after the end are hidden bytes.
        open.finished() -> return if (open.remaining == 0) NEEDS_INPUT else REFUSED
        open.needsInput() -> return NEEDS_INPUT
        else -> return REFUSED
      }
    }
    return HAS_MORE
  }

  /** Releases native memory. The object cannot read after it. */
  fun close() {
    inflater?.end()
  }

  private fun accept(bytes: ByteArray, length: Int): Boolean {
    sizeBytes += length
    if (sizeBytes > limitBytes) return false
    digest.update(bytes, length)
    checksum.update(bytes, 0, length)
    kept?.write(bytes, 0, length)
    return true
  }

  companion object {
    const val NEEDS_INPUT = 0
    const val HAS_MORE = 1
    const val REFUSED = 2

    /** The most content that one call makes, and thus the length of one call. */
    private const val STEP_BYTES = 512 * 1024
  }
}

private const val BLOCK_BYTES = 64 * 1024
