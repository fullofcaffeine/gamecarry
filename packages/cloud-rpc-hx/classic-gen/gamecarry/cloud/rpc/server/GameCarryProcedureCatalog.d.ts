import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {GameCarryProcedureDef, GameCarryAuthorizedRpcContext} from "./GameCarryRpcTypes.js"

/**
 * Exact product procedure catalogue. No route is discovered by reflection.
 */
export declare class GameCarryProcedureCatalog {
	static catalog(): GameCarryProcedureDef<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext>
	static deleteArchive(): GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext>
}

//# sourceMappingURL=GameCarryProcedureCatalog.d.ts.map
