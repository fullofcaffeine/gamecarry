package gamecarry.contracts.cloud;

/**
 * Versioned evidence about an observed deletion result.
 *
 * Producing this shape is not permission to claim success. Application code
 * may set `deleted` only after it has observed the durable provider outcome.
 */
typedef DeleteArchiveReceipt = {
  final formatVersion:DeleteArchiveReceiptVersion;
  final operationId:String;
  final idempotencyKey:String;
  final archiveId:String;
  final expectedManifestDigest:String;
  final observedManifestDigest:String;
  final deleted:Bool;
  final finishedAt:String;
}
