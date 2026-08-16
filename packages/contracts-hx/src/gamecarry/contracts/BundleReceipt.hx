package gamecarry.contracts;

import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.BundleManifest.BundleManifest;

/** A writer can report emitted bytes, but it cannot verify the open archive. */
@:ts.type('"emitted"')
enum abstract BundleCreationOutcome(String) {
  final Emitted = "emitted";
}

/** Independent post-close verification result. */
@:ts.type('"verified" | "invalid"')
enum abstract BundleVerificationOutcome(String) {
  final Verified = "verified";
  final Invalid = "invalid";
}

/** Final result of publishing a verified bundle to one destination. */
@:ts.type('"published" | "failed" | "uncertain"')
enum abstract BundlePublicationOutcome(String) {
  final Published = "published";
  final Failed = "failed";
  final Uncertain = "uncertain";
}

/**
 * Receipt written before the manifest while the archive writer is active.
 *
 * It intentionally has no manifest or bundle digest. Those bytes do not exist
 * until after this receipt and the manifest are written and the archive closes.
 */
typedef BundleCreationReceipt = {
  final formatVersion:String;
  final receiptId:String;
  final operationId:String;
  final bundleId:String;
  final planDigest:String;
  final startedAt:String;
  final finishedAt:String;
  final outcome:BundleCreationOutcome;
  final emittedEntryCount:String;
  final emittedPayloadBytes:String;
  final warnings:Array<BundleWarning>;
}

/** Evidence produced only after the immutable archive is closed and reread. */
typedef BundleVerificationReceipt = {
  final formatVersion:String;
  final receiptId:String;
  final bundleId:String;
  final bundleDigest:String;
  final manifestDigest:String;
  final verifiedAt:String;
  final outcome:BundleVerificationOutcome;
  final observedEntryCount:String;
  final observedPayloadBytes:String;
  final issues:Array<BundleWarning>;
}

/** Opaque provider object identity. It is not a credential or native path. */
typedef BundlePublicationDestination = {
  final providerId:String;
  final objectId:String;
}

/** Evidence produced after a verified bundle is committed to one destination. */
typedef BundlePublicationReceipt = {
  final formatVersion:String;
  final receiptId:String;
  final bundleId:String;
  final bundleDigest:String;
  final manifestDigest:String;
  final verificationReceiptId:String;
  final verificationReceiptDigest:String;
  final destination:BundlePublicationDestination;
  final finishedAt:String;
  final outcome:BundlePublicationOutcome;
  final issues:Array<BundleWarning>;
}

/**
 * One candidate bundle lifecycle whose canonical links must agree.
 *
 * Creation evidence is required because the manifest refers to it. A bundle
 * can exist before verification or publication, so those later stages remain
 * optional. Publication is valid only when verified evidence is also present.
 */
typedef BundleLifecycleEvidence = {
  final manifest:BundleManifest;
  final creationReceipt:BundleCreationReceipt;
  final verificationReceipt:Null<BundleVerificationReceipt>;
  final publicationReceipt:Null<BundlePublicationReceipt>;
}
