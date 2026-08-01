package gamecarry.hxrpc.proof;

import gamecarry.hxrpc.proof.ArchiveTypes.ArchiveSummary;
import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesInput;
import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesOutput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveInput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveOutput;

/** Product-local handlers used to prove the Haxe-to-tRPC boundary. */
class ArchiveProcedures {
  static final archivesByOwner:Map<String, Array<ArchiveSummary>> = [
    "owner-demo" => [
      {id: "archive-1", displayName: "Before rename", verified: true},
      {id: "archive-2", displayName: "Portable backup", verified: false}
    ]
  ];

  @:expose("listArchives")
  @:genes.moduleFunction("listArchives")
  public static function list(input:ListArchivesInput):ListArchivesOutput {
    final archives = archivesByOwner.get(input.ownerId);
    return {archives: archives == null ? [] : archives.map(copyArchive)};
  }

  @:expose("renameArchive")
  @:genes.moduleFunction("renameArchive")
  public static function rename(input:RenameArchiveInput):RenameArchiveOutput {
    final archives = archivesByOwner.get(input.ownerId);
    if (archives == null)
      throw new HxRpcValidationError("archive.ownerNotFound", "$input.ownerId", "Archive owner was not found.");

    for (archive in archives) {
      if (archive.id == input.archiveId) {
        final renamed:ArchiveSummary = {
          id: archive.id,
          displayName: input.displayName,
          verified: archive.verified
        };
        archives[archives.indexOf(archive)] = renamed;
        return {archive: copyArchive(renamed)};
      }
    }
    throw new HxRpcValidationError("archive.notFound", "$input.archiveId", "Archive was not found.");
  }

  static function copyArchive(value:ArchiveSummary):ArchiveSummary
    return {id: value.id, displayName: value.displayName, verified: value.verified};
}
