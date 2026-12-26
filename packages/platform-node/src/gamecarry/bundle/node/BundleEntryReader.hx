package gamecarry.bundle.node;

import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import js.node.Buffer;
import tink.core.Future;

/**
 * Receives the bytes of one bundle, entry by entry.
 *
 * The reader waits for each `done` before it continues, so a slow disk does not
 * fill the memory. `done(false)` stops the read. The receiver keeps its own
 * reason, because the reader only reports `hostFailed` then.
 */
interface BundleEntryReceiver {
  /** The digest of the complete opened file. The reader has not streamed an entry yet. */
  function begin(bundleDigest:String, done:Bool->Void):Void;

  function openEntry(archivePath:String, done:Bool->Void):Void;
  function writeEntry(bytes:Buffer, done:Bool->Void):Void;

  /** The size and the digest of the bytes that `writeEntry` received. */
  function closeEntry(sizeBytes:String, sha256:String, done:Bool->Void):Void;
}

/**
 * Reads one bundle like a verification and gives the bytes to a receiver.
 *
 * One file handle serves the digest of the whole file and every entry. The
 * result is a success only if the opened file did not change during the read.
 */
interface BundleEntryReader {
  function readEntries(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
    receiver:BundleEntryReceiver):Future<BundleVerificationObservationResult>;
}
