import {CatalogInputRpcSchema} from "../schema/CatalogInputRpcSchema.js"
import {CatalogPageRpcSchema} from "../schema/CatalogPageRpcSchema.js"
import {GameCarryRpcAccess} from "./GameCarryRpcTypes.js"
import {GameCarryPermission} from "../../../auth/gamecarry/GameCarryPermission.js"
import {DeleteArchiveInputRpcSchema} from "../schema/DeleteArchiveInputRpcSchema.js"
import {DeleteArchiveReceiptRpcSchema} from "../schema/DeleteArchiveReceiptRpcSchema.js"
import {Register} from "../../../../genes/Register.js"
import type {GameCarryProcedureDef, GameCarryAuthorizedRpcContext} from "./GameCarryRpcTypes.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"

/**
 * Exact product procedure catalogue. No route is discovered by reflection.
 */
export class GameCarryProcedureCatalog {
	declare static catalogValue: GameCarryProcedureDef<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext>;
	declare static deleteArchiveValue: GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext>;
	static catalog(): GameCarryProcedureDef<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext> {
		return GameCarryProcedureCatalog.catalogValue;
	}
	static deleteArchive(): GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext> {
		return GameCarryProcedureCatalog.deleteArchiveValue;
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.server.GameCarryProcedureCatalog"
	}
	get __class__(): Function {
		return GameCarryProcedureCatalog
	}
}
Register.setHxClass("gamecarry.cloud.rpc.server.GameCarryProcedureCatalog", GameCarryProcedureCatalog);


GameCarryProcedureCatalog.catalogValue = Object.freeze({"id": "archive.catalog", "kind": "query", "input": CatalogInputRpcSchema.instance, "output": CatalogPageRpcSchema.instance, "access": GameCarryRpcAccess.requires(GameCarryPermission.ReadArchiveCatalog), "businessErrorSet": "catalog"})
GameCarryProcedureCatalog.deleteArchiveValue = Object.freeze({"id": "archive.delete", "kind": "mutation", "input": DeleteArchiveInputRpcSchema.instance, "output": DeleteArchiveReceiptRpcSchema.instance, "access": GameCarryRpcAccess.requires(GameCarryPermission.DeleteArchive), "businessErrorSet": "deleteArchive"})
//# sourceMappingURL=GameCarryProcedureCatalog.ts.map
