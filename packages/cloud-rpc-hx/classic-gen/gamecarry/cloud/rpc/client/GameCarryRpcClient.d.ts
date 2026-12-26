import {Outcome} from "../../../../tink/core/Outcome.js"
import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {RpcCallError} from "./RpcCallError.js"

/**
 * Typed Haxe facade over tRPC's official untyped client and `httpLink`.
 *
 * Input is encoded before dispatch. Successful output and public application
 * failures are decoded before trusted application code can observe them.
 */
export declare class GameCarryRpcClient {
	catalog(input: CatalogInput, signal?: globalThis.AbortSignal | null): globalThis.Promise<Outcome<CatalogPage, RpcCallError>>
	deleteArchive(input: DeleteArchiveInput, signal?: globalThis.AbortSignal | null): globalThis.Promise<Outcome<DeleteArchiveReceipt, RpcCallError>>
	static connect(url: string): GameCarryRpcClient
}

//# sourceMappingURL=GameCarryRpcClient.d.ts.map
