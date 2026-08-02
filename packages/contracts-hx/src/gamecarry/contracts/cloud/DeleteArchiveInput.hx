package gamecarry.contracts.cloud;

/**
 * Requests deletion of the exact immutable archive version the caller saw.
 *
 * The expected digest prevents a stale client from deleting replacement data,
 * while the idempotency key makes a retry refer to the same operation.
 */
typedef DeleteArchiveInput = {
  final archiveId:String;
  final expectedManifestDigest:String;
  final idempotencyKey:String;
}
