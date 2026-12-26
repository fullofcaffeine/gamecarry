import {Outcome} from "../../../../tink/core/Outcome.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"
import {RpcSchema} from "../RpcSchema.js"

/**
 * Explicit runtime contract for archive.catalog input.
 */
export declare class CatalogInputRpcSchema implements RpcSchema<CatalogInput> {
	constructor()
	decode(raw: unknown): Outcome<CatalogInput, RpcValidationFailure>
	encode(value: CatalogInput): Outcome<unknown, RpcValidationFailure>
	static instance: CatalogInputRpcSchema
}

//# sourceMappingURL=CatalogInputRpcSchema.d.ts.map
