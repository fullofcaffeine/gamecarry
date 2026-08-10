import {CatalogInputRpcSchema} from "../schema/CatalogInputRpcSchema.js"
import {CatalogPageRpcSchema} from "../schema/CatalogPageRpcSchema.js"
import {DeleteArchiveInputRpcSchema} from "../schema/DeleteArchiveInputRpcSchema.js"
import {DeleteArchiveReceiptRpcSchema} from "../schema/DeleteArchiveReceiptRpcSchema.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Exact product procedure catalogue. No route is discovered by reflection.
 */
export const GameCarryProcedureCatalog = Register.hxClasses()["gamecarry.cloud.rpc.server.GameCarryProcedureCatalog"] =
class GameCarryProcedureCatalog {
	static catalog() {
		return GameCarryProcedureCatalog.catalogValue;
	}
	static deleteArchive() {
		return GameCarryProcedureCatalog.deleteArchiveValue;
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.server.GameCarryProcedureCatalog"
	}
	get __class__() {
		return GameCarryProcedureCatalog
	}
}


GameCarryProcedureCatalog.catalogValue = Object.freeze({"id": "archive.catalog", "kind": "query", "input": CatalogInputRpcSchema.instance, "output": CatalogPageRpcSchema.instance, "access": "authenticated", "businessErrorSet": "catalog"})
GameCarryProcedureCatalog.deleteArchiveValue = Object.freeze({"id": "archive.delete", "kind": "mutation", "input": DeleteArchiveInputRpcSchema.instance, "output": DeleteArchiveReceiptRpcSchema.instance, "access": "authenticated", "businessErrorSet": "deleteArchive"})
//# sourceMappingURL=GameCarryProcedureCatalog.js.map