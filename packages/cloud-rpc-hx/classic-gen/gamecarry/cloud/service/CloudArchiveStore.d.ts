import {CatalogPage} from "../../contracts/cloud/CatalogPage.js"
import {CloudRequestCancellation} from "./CloudRequestCancellation.js"

/**
 * Exact account-scoped request for an archive deletion mutation.
 */
export type CloudArchiveDeleteCommand = {
	accountId: string,
	archiveId: string,
	expectedManifestDigest: string,
	idempotencyKey: string,
	requestId: string
}

/**
 * Provider-neutral durable facts observed after deletion.
 */
export type CloudArchiveDeleteObservation = {
	finishedAt: string,
	observedManifestDigest: string,
	operationId: string
}

/**
 * Result of the read-only ownership check before any delete mutation.
 */
export declare namespace CloudArchiveOwnershipResult {
	export type Unavailable = {_hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Unavailable: Unavailable
	export type PreviouslyDeleted = {_hx_index: 1, observation: CloudArchiveDeleteObservation, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const PreviouslyDeleted: (observation: CloudArchiveDeleteObservation) => CloudArchiveOwnershipResult
	export type Owned = {_hx_index: 0, manifestDigest: string, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Owned: (manifestDigest: string) => CloudArchiveOwnershipResult
	export type NotFound = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const NotFound: NotFound
	export type IdempotencyConflict = {_hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const IdempotencyConflict: IdempotencyConflict
	export type Cancelled = {_hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Cancelled: Cancelled
	export type AccessDenied = {_hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const AccessDenied: AccessDenied
}

/**
 * Result of the read-only ownership check before any delete mutation.
 */
export declare type CloudArchiveOwnershipResult =
	| CloudArchiveOwnershipResult.Unavailable
	| CloudArchiveOwnershipResult.PreviouslyDeleted
	| CloudArchiveOwnershipResult.Owned
	| CloudArchiveOwnershipResult.NotFound
	| CloudArchiveOwnershipResult.IdempotencyConflict
	| CloudArchiveOwnershipResult.Cancelled
	| CloudArchiveOwnershipResult.AccessDenied

/**
 * Result of the atomic expected-digest and idempotent delete mutation.
 */
export declare namespace CloudArchiveDeleteResult {
	export type Uncertain = {_hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Uncertain: Uncertain
	export type Unavailable = {_hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Unavailable: Unavailable
	export type NotFound = {_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const NotFound: NotFound
	export type IdempotencyConflict = {_hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const IdempotencyConflict: IdempotencyConflict
	export type DigestConflict = {_hx_index: 2, observedManifestDigest: string, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const DigestConflict: (observedManifestDigest: string) => CloudArchiveDeleteResult
	export type Deleted = {_hx_index: 0, observation: CloudArchiveDeleteObservation, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Deleted: (observation: CloudArchiveDeleteObservation) => CloudArchiveDeleteResult
	export type Cancelled = {_hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Cancelled: Cancelled
}

/**
 * Result of the atomic expected-digest and idempotent delete mutation.
 */
export declare type CloudArchiveDeleteResult =
	| CloudArchiveDeleteResult.Uncertain
	| CloudArchiveDeleteResult.Unavailable
	| CloudArchiveDeleteResult.NotFound
	| CloudArchiveDeleteResult.IdempotencyConflict
	| CloudArchiveDeleteResult.DigestConflict
	| CloudArchiveDeleteResult.Deleted
	| CloudArchiveDeleteResult.Cancelled

/**
 * Result of one account-scoped verified catalogue query.
 */
export declare namespace CloudArchiveCatalogResult {
	export type Unavailable = {_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Unavailable: Unavailable
	export type Page = {_hx_index: 0, value: CatalogPage, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Page: (value: CatalogPage) => CloudArchiveCatalogResult
	export type Cancelled = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Cancelled: Cancelled
}

/**
 * Result of one account-scoped verified catalogue query.
 */
export declare type CloudArchiveCatalogResult =
	| CloudArchiveCatalogResult.Unavailable
	| CloudArchiveCatalogResult.Page
	| CloudArchiveCatalogResult.Cancelled

/**
 * Metadata-store port used by the cloud application service.
 *
 * Implementations must scope every query to `accountId`. `deleteExact` must
 * atomically enforce the expected digest and idempotency command. Archive bytes
 * and provider credentials do not cross this interface.
 */
export declare interface CloudArchiveStore {
	catalog(accountId: string, cursor: string | null, limit: number, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveCatalogResult>
	inspectDeletion(command: CloudArchiveDeleteCommand, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveOwnershipResult>
	deleteExact(command: CloudArchiveDeleteCommand, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveDeleteResult>
}

//# sourceMappingURL=CloudArchiveStore.d.ts.map
