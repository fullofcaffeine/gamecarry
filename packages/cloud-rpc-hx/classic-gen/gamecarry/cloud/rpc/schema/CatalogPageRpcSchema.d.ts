import {Outcome} from "../../../../tink/core/Outcome.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"
import {RpcSchema} from "../RpcSchema.js"

/**
 * Explicit runtime contract for archive.catalog output.
 */
export declare class CatalogPageRpcSchema implements RpcSchema<CatalogPage> {
	constructor()
	decode(raw: unknown): Outcome<CatalogPage, RpcValidationFailure>
	encode(value: CatalogPage): Outcome<unknown, RpcValidationFailure>
	static instance: CatalogPageRpcSchema
}

//# sourceMappingURL=CatalogPageRpcSchema.d.ts.map
