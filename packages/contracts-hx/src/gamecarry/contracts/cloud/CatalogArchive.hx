package gamecarry.contracts.cloud;

/** Metadata for one immutable, verified cloud archive. */
typedef CatalogArchive = {
  final archiveId:String;
  final manifestDigest:String;
  final sizeBytes:String;
  final verifiedAt:String;
}
