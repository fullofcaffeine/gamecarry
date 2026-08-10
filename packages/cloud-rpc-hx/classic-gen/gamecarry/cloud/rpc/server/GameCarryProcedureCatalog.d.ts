import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {GameCarryProcedureDef} from "./GameCarryRpcTypes.js"

/**
 * Exact product procedure catalogue. No route is discovered by reflection.
 */
export declare class GameCarryProcedureCatalog {
	static catalog(): GameCarryProcedureDef<CatalogInput, CatalogPage>
	static deleteArchive(): GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt>
}

//# sourceMappingURL=GameCarryProcedureCatalog.d.ts.map