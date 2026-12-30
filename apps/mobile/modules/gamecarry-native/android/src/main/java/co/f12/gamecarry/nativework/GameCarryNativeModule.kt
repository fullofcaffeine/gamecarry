package co.f12.gamecarry.nativework

import android.content.Intent
import android.net.Uri
import expo.modules.kotlin.exception.Exceptions
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import expo.modules.kotlin.sharedobjects.SharedObject
import java.io.File

class SharedDigest : SharedObject() {
  val digest = ByteDigest()
}

class SharedEntryReader(val reader: EntryReader) : SharedObject() {
  // The reader can be without a last call after a stop, so the system closes it.
  override fun sharedObjectDidRelease() = reader.close()
}

/**
 * The byte work of `NativeArchiveCodec`, and the identity of the installed
 * application. It opens no file that a caller names.
 */
class GameCarryNativeModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("GameCarryNative")

    // Expo Intent Launcher needs a component name to limit VIEW to one
    // package. A provider URI gives access to this one file only. Haxe
    // chooses the recipient and handles the absence of a matching activity.
    AsyncFunction("openFile") { address: String, mime: String, targetPackage: String ->
      val activity = appContext.throwingActivity
      val uri = Uri.parse(address)
      require(uri.scheme == "content" && uri.authority == activity.packageName + ".FileSystemFileProvider")
      require(targetPackage.isNotBlank() && targetPackage != activity.packageName)
      val intent = Intent(Intent.ACTION_VIEW)
        .setPackage(targetPackage)
        .setDataAndType(uri, mime)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      activity.startActivity(intent)
    }

    Function("textDigest") { text: String -> ByteDigest.ofText(text) }

    Function("openDigest") { SharedDigest() }

    Function("openEntry") { method: Int, limitBytes: Double, keepContent: Boolean ->
      SharedEntryReader(EntryReader(method, limitBytes.toLong(), keepContent))
    }

    // An asynchronous function does not run on the thread of JavaScript.
    AsyncFunction("program") {
      val context = appContext.reactContext ?: throw Exceptions.ReactContextLost()
      val info = context.packageManager.getPackageInfo(context.packageName, 0)
      mapOf(
        "version" to (info.versionName ?: ""),
        "digest" to File(context.applicationInfo.sourceDir).inputStream().use(ByteDigest::of)
      )
    }

    Class(SharedDigest::class) {
      Function("update") { self: SharedDigest, bytes: ByteArray -> self.digest.update(bytes) }
      Function("finish") { self: SharedDigest -> self.digest.finish() }
    }

    Class(SharedEntryReader::class) {
      Function("write") { self: SharedEntryReader, packed: ByteArray -> self.reader.write(packed) }
      Function("resume") { self: SharedEntryReader -> self.reader.resume() }
      Function("finish") { self: SharedEntryReader -> self.reader.finish() }
      Function("sizeBytes") { self: SharedEntryReader -> self.reader.sizeBytes.toDouble() }
      Function("crc32") { self: SharedEntryReader -> self.reader.crc32 }
      Function("content") { self: SharedEntryReader -> self.reader.content }
      Function("close") { self: SharedEntryReader -> self.reader.close() }
    }
  }
}
