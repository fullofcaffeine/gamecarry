package gamecarry.hxrpc.proof;

import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesInput;
import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesOutput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveInput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveOutput;

/** Typed Haxe client facade over the audited transport seam. */
class ArchiveClient {
  final transport:HxRpcTransport;

  public function new(transport:HxRpcTransport) {
    this.transport = transport;
  }

  public function list(input:ListArchivesInput):js.lib.Promise<ListArchivesOutput>
    return transport.query("archives.list", input).then(ArchiveCodec.listOutput);

  public function rename(input:RenameArchiveInput):js.lib.Promise<RenameArchiveOutput>
    return transport.mutation("archives.rename", input).then(ArchiveCodec.renameOutput);
}
