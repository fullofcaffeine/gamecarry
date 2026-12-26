import {Register} from "../../../genes/Register.js"

/**
 * Versioned evidence about an observed deletion result.
 *
 * Producing this shape is not permission to claim success. Application code
 * may set `deleted` only after it has observed the durable provider outcome.
 */
export type DeleteArchiveReceipt = {
	archiveId: string,
	deleted: boolean,
	expectedManifestDigest: string,
	finishedAt: string,
	formatVersion: 'gamecarry.archive-delete-receipt@1',
	idempotencyKey: string,
	observedManifestDigest: string,
	operationId: string
}

//# sourceMappingURL=DeleteArchiveReceipt.ts.map
