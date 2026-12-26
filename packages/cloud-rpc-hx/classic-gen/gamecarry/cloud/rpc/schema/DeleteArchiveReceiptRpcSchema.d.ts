import {Outcome} from "../../../../tink/core/Outcome.js"
import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"
import {RpcSchema} from "../RpcSchema.js"

/**
 * Explicit runtime contract for archive.delete output.
 */
export declare class DeleteArchiveReceiptRpcSchema implements RpcSchema<DeleteArchiveReceipt> {
	constructor()
	decode(raw: unknown): Outcome<DeleteArchiveReceipt, RpcValidationFailure>
	encode(value: DeleteArchiveReceipt): Outcome<unknown, RpcValidationFailure>
	static instance: DeleteArchiveReceiptRpcSchema
}

//# sourceMappingURL=DeleteArchiveReceiptRpcSchema.d.ts.map
