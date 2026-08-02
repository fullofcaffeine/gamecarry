package gamecarry.contracts.cloud;

/** Stable v1 product errors; adding a value is breaking until clients can preserve unknown codes. */
enum abstract RpcErrorCode(String) to String {
  final InvalidInput = "INVALID_INPUT";
  final AuthRequired = "AUTH_REQUIRED";
  final ArchiveAccessDenied = "ARCHIVE_ACCESS_DENIED";
  final CatalogUnavailable = "CATALOG_UNAVAILABLE";
  final ArchiveNotFound = "ARCHIVE_NOT_FOUND";
  final ArchiveDigestConflict = "ARCHIVE_DIGEST_CONFLICT";
  final ArchiveIdempotencyConflict = "ARCHIVE_IDEMPOTENCY_CONFLICT";
  final ArchiveDeleteFailed = "ARCHIVE_DELETE_FAILED";
  final Internal = "INTERNAL";
}
