import {Register} from "../../../genes/Register.js"

/**
 * Requests deletion of the exact immutable archive version the caller saw.
 *
 * The expected digest prevents a stale client from deleting replacement data,
 * while the idempotency key makes a retry refer to the same operation.
 */
export type DeleteArchiveInput = {
	archiveId: string,
	expectedManifestDigest: string,
	idempotencyKey: string
}

//# sourceMappingURL=DeleteArchiveInput.ts.map
