package gamecarry.cloud.rpc.server;

import gamecarry.cloud.rpc.schema.CatalogInputRpcSchema;
import gamecarry.cloud.rpc.schema.CatalogPageRpcSchema;
import gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema;
import gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureDef;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureId;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureKind;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcAccess;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryBusinessErrorSet;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import js.lib.Object;

/** Exact product procedure catalogue. No route is discovered by reflection. */
final class GameCarryProcedureCatalog {
  static final catalogValue:GameCarryProcedureDef<CatalogInput, CatalogPage> = Object.freeze(({
    id: GameCarryProcedureId.ArchiveCatalog,
    kind: GameCarryProcedureKind.Query,
    input: CatalogInputRpcSchema.instance,
    output: CatalogPageRpcSchema.instance,
    access: GameCarryRpcAccess.Authenticated,
    businessErrorSet: GameCarryBusinessErrorSet.Catalog
  } : GameCarryProcedureDef<CatalogInput, CatalogPage>));

  static final deleteArchiveValue:GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt> = Object.freeze(({
    id: GameCarryProcedureId.ArchiveDelete,
    kind: GameCarryProcedureKind.Mutation,
    input: DeleteArchiveInputRpcSchema.instance,
    output: DeleteArchiveReceiptRpcSchema.instance,
    access: GameCarryRpcAccess.Authenticated,
    businessErrorSet: GameCarryBusinessErrorSet.DeleteArchive
  } : GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt>));

  public static function catalog():GameCarryProcedureDef<CatalogInput, CatalogPage>
    return catalogValue;

  public static function deleteArchive():GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt>
    return deleteArchiveValue;
}
