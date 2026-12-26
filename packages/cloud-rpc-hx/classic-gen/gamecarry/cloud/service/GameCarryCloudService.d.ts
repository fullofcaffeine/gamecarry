import {DeleteArchiveReceipt} from "../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../contracts/cloud/CatalogInput.js"
import {CloudRequestCancellation} from "./CloudRequestCancellation.js"
import {CloudCallResult} from "./CloudCallResult.js"
import {CloudArchiveStore} from "./CloudArchiveStore.js"
import {Principal} from "../../auth/Principal.js"

/**
 * Account-scoped archive catalogue and deletion application service.
 *
 * Authentication creates the principal before this service runs. This service
 * still checks archive ownership before it permits the delete mutation. The
 * store must then enforce ownership, expected digest, and idempotency atomically.
 */
export declare class GameCarryCloudService {
	constructor(store: CloudArchiveStore)
	catalog(principal: Principal<string>, input: CatalogInput, cancellation: CloudRequestCancellation): globalThis.Promise<CloudCallResult<CatalogPage>>
	deleteArchive(principal: Principal<string>, requestId: string, input: DeleteArchiveInput, cancellation: CloudRequestCancellation): globalThis.Promise<CloudCallResult<DeleteArchiveReceipt>>
}

//# sourceMappingURL=GameCarryCloudService.d.ts.map
