package gamecarry.hxrpc.proof;

/** Input for the archive catalogue query. */
typedef ListArchivesInput = {
  final ownerId:String;
}

/** A small catalogue record. Archive bytes deliberately do not travel here. */
typedef ArchiveSummary = {
  final id:String;
  final displayName:String;
  final verified:Bool;
}

typedef ListArchivesOutput = {
  final archives:Array<ArchiveSummary>;
}

/** Input for the proof mutation. */
typedef RenameArchiveInput = {
  final ownerId:String;
  final archiveId:String;
  final displayName:String;
}

typedef RenameArchiveOutput = {
  final archive:ArchiveSummary;
}
