import {RpcIssue} from "./RpcIssue.js"
import {RpcErrorDetail} from "./RpcErrorDetail.js"

/**
 * Safe versioned application failure.
 *
 * Native errors, stacks, paths, provider payloads, credentials, and arbitrary
 * values deliberately have no place in this wire shape.
 */
export type RpcApplicationError = {
	code: string,
	details: RpcErrorDetail[],
	formatVersion: 'gamecarry.rpc-error@1',
	issues: RpcIssue[],
	message: string,
	retry: string
}

//# sourceMappingURL=RpcApplicationError.d.ts.map
