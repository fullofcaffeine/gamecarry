import {Outcome} from "../../../../tink/core/Outcome.js"
import {RpcIssue} from "../../../contracts/cloud/RpcIssue.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Shared fail-closed execution for the four explicit product schemas.
 */
export declare class ExplicitRpcSchema {
	static decode<T>(raw: unknown, reader: ((arg0: unknown) => T)): Outcome<T, RpcValidationFailure>
	static encode<T>(value: T, reader: ((arg0: unknown) => T)): Outcome<unknown, RpcValidationFailure>
}

export declare class RpcSchemaAbort {
	constructor(issue: RpcIssue)
	issue: RpcIssue
}

//# sourceMappingURL=ExplicitRpcSchema.d.ts.map
