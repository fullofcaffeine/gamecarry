import {Register} from "../../../genes/Register.js"
import type {RpcIssue} from "../../contracts/cloud/RpcIssue.js"

/**
 * Bounded schema-authored reasons why an untrusted RPC value was rejected.
 */
export type RpcValidationFailure = {
	issues: RpcIssue[]
}

//# sourceMappingURL=RpcValidationFailure.ts.map
