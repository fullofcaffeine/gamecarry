import {Register} from "../../../genes/Register.js"
import type {RpcErrorDetail} from "./RpcErrorDetail.js"
import type {RpcIssue} from "./RpcIssue.js"

/**
 * Safe versioned application failure.
 *
 * Native errors, stacks, paths, provider payloads, credentials, and arbitrary
 * values deliberately have no place in this wire shape.
 */
export type RpcApplicationError = {
	code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT",
	details: RpcErrorDetail[],
	formatVersion: 'gamecarry.rpc-error@1',
	issues: RpcIssue[],
	message: string,
	retry: "backoff" | "immediate" | "never" | "userAction"
}

//# sourceMappingURL=RpcApplicationError.ts.map
