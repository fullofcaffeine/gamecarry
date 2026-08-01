package gamecarry.hxrpc.proof;

import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesInput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveInput;

/** Direct ESM parsers consumed by tRPC's ordinary `.input(parser)` API. */
class ArchiveParsers {
  @:expose("parseListArchivesInput")
  @:genes.moduleFunction("parseListArchivesInput")
  public static function listInput(value:Dynamic):ListArchivesInput
    return ArchiveCodec.listInput(value);

  @:expose("parseRenameArchiveInput")
  @:genes.moduleFunction("parseRenameArchiveInput")
  public static function renameInput(value:Dynamic):RenameArchiveInput
    return ArchiveCodec.renameInput(value);
}
