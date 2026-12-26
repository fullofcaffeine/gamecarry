import {Outcome} from "../../../../tink/core/Outcome.js"
import {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"
import {RpcSchema} from "../RpcSchema.js"

/**
 * Explicit runtime contract for a safe public application failure.
 */
export declare class RpcApplicationErrorRpcSchema implements RpcSchema<RpcApplicationError> {
	constructor()
	decode(raw: unknown): Outcome<RpcApplicationError, RpcValidationFailure>
	encode(value: RpcApplicationError): Outcome<unknown, RpcValidationFailure>
	static instance: RpcApplicationErrorRpcSchema
}

//# sourceMappingURL=RpcApplicationErrorRpcSchema.d.ts.map
