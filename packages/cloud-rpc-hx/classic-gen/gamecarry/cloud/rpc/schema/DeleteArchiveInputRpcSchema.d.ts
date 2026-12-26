import {Outcome} from "../../../../tink/core/Outcome.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"
import {RpcSchema} from "../RpcSchema.js"

/**
 * Explicit runtime contract for archive.delete input.
 */
export declare class DeleteArchiveInputRpcSchema implements RpcSchema<DeleteArchiveInput> {
	constructor()
	decode(raw: unknown): Outcome<DeleteArchiveInput, RpcValidationFailure>
	encode(value: DeleteArchiveInput): Outcome<unknown, RpcValidationFailure>
	static instance: DeleteArchiveInputRpcSchema
}

//# sourceMappingURL=DeleteArchiveInputRpcSchema.d.ts.map
