import {Register} from "../../../genes/Register.js"
import type {CatalogPage} from "../../contracts/cloud/CatalogPage.js"
import type {CloudRequestCancellation} from "./CloudRequestCancellation.js"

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
	export const __ename__: string;
	export type Owned = {_hx_index: 0, manifestDigest: string, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Owned: (manifestDigest: string) => CloudArchiveOwnershipResult;
	export type PreviouslyDeleted = {_hx_index: 1, observation: CloudArchiveDeleteObservation, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const PreviouslyDeleted: (observation: CloudArchiveDeleteObservation) => CloudArchiveOwnershipResult;
	export type NotFound = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const NotFound: NotFound;
	export type AccessDenied = {_hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const AccessDenied: AccessDenied;
	export type IdempotencyConflict = {_hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const IdempotencyConflict: IdempotencyConflict;
	export type Unavailable = {_hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Unavailable: Unavailable;
	export type Cancelled = {_hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
	export const Cancelled: Cancelled;
	export type __Construct = typeof Owned | typeof PreviouslyDeleted | typeof NotFound | typeof AccessDenied | typeof IdempotencyConflict | typeof Unavailable | typeof Cancelled;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof NotFound | typeof AccessDenied | typeof IdempotencyConflict | typeof Unavailable | typeof Cancelled;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Result of the read-only ownership check before any delete mutation.
 */
export type CloudArchiveOwnershipResult =
	| CloudArchiveOwnershipResult.Owned
	| CloudArchiveOwnershipResult.PreviouslyDeleted
	| CloudArchiveOwnershipResult.NotFound
	| CloudArchiveOwnershipResult.AccessDenied
	| CloudArchiveOwnershipResult.IdempotencyConflict
	| CloudArchiveOwnershipResult.Unavailable
	| CloudArchiveOwnershipResult.Cancelled
export function CloudArchiveOwnershipResult() {}

Register.setHxEnum("gamecarry.cloud.service.CloudArchiveOwnershipResult", CloudArchiveOwnershipResult);

Object.assign(CloudArchiveOwnershipResult, {
	__ename__: "gamecarry.cloud.service.CloudArchiveOwnershipResult",
	Owned: Object.assign((manifestDigest: string) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult", "manifestDigest": manifestDigest}), {_hx_name: "Owned", __params__: ["manifestDigest"]}),
	PreviouslyDeleted: Object.assign((observation: CloudArchiveDeleteObservation) => ({_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult", "observation": observation}), {_hx_name: "PreviouslyDeleted", __params__: ["observation"]}),
	NotFound: {_hx_name: "NotFound", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	AccessDenied: {_hx_name: "AccessDenied", _hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	IdempotencyConflict: {_hx_name: "IdempotencyConflict", _hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	Unavailable: {_hx_name: "Unavailable", _hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
});

Object.assign(CloudArchiveOwnershipResult, {
	__constructs__: [CloudArchiveOwnershipResult.Owned, CloudArchiveOwnershipResult.PreviouslyDeleted, CloudArchiveOwnershipResult.NotFound, CloudArchiveOwnershipResult.AccessDenied, CloudArchiveOwnershipResult.IdempotencyConflict, CloudArchiveOwnershipResult.Unavailable, CloudArchiveOwnershipResult.Cancelled],
	__empty_constructs__: [CloudArchiveOwnershipResult.NotFound, CloudArchiveOwnershipResult.AccessDenied, CloudArchiveOwnershipResult.IdempotencyConflict, CloudArchiveOwnershipResult.Unavailable, CloudArchiveOwnershipResult.Cancelled]
});

/**
 * Result of the atomic expected-digest and idempotent delete mutation.
 */
export declare namespace CloudArchiveDeleteResult {
	export const __ename__: string;
	export type Deleted = {_hx_index: 0, observation: CloudArchiveDeleteObservation, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Deleted: (observation: CloudArchiveDeleteObservation) => CloudArchiveDeleteResult;
	export type NotFound = {_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const NotFound: NotFound;
	export type DigestConflict = {_hx_index: 2, observedManifestDigest: string, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const DigestConflict: (observedManifestDigest: string) => CloudArchiveDeleteResult;
	export type IdempotencyConflict = {_hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const IdempotencyConflict: IdempotencyConflict;
	export type Unavailable = {_hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Unavailable: Unavailable;
	export type Uncertain = {_hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Uncertain: Uncertain;
	export type Cancelled = {_hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
	export const Cancelled: Cancelled;
	export type __Construct = typeof Deleted | typeof NotFound | typeof DigestConflict | typeof IdempotencyConflict | typeof Unavailable | typeof Uncertain | typeof Cancelled;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof NotFound | typeof IdempotencyConflict | typeof Unavailable | typeof Uncertain | typeof Cancelled;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Result of the atomic expected-digest and idempotent delete mutation.
 */
export type CloudArchiveDeleteResult =
	| CloudArchiveDeleteResult.Deleted
	| CloudArchiveDeleteResult.NotFound
	| CloudArchiveDeleteResult.DigestConflict
	| CloudArchiveDeleteResult.IdempotencyConflict
	| CloudArchiveDeleteResult.Unavailable
	| CloudArchiveDeleteResult.Uncertain
	| CloudArchiveDeleteResult.Cancelled
export function CloudArchiveDeleteResult() {}

Register.setHxEnum("gamecarry.cloud.service.CloudArchiveDeleteResult", CloudArchiveDeleteResult);

Object.assign(CloudArchiveDeleteResult, {
	__ename__: "gamecarry.cloud.service.CloudArchiveDeleteResult",
	Deleted: Object.assign((observation: CloudArchiveDeleteObservation) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult", "observation": observation}), {_hx_name: "Deleted", __params__: ["observation"]}),
	NotFound: {_hx_name: "NotFound", _hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	DigestConflict: Object.assign((observedManifestDigest: string) => ({_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult", "observedManifestDigest": observedManifestDigest}), {_hx_name: "DigestConflict", __params__: ["observedManifestDigest"]}),
	IdempotencyConflict: {_hx_name: "IdempotencyConflict", _hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Unavailable: {_hx_name: "Unavailable", _hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Uncertain: {_hx_name: "Uncertain", _hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
});

Object.assign(CloudArchiveDeleteResult, {
	__constructs__: [CloudArchiveDeleteResult.Deleted, CloudArchiveDeleteResult.NotFound, CloudArchiveDeleteResult.DigestConflict, CloudArchiveDeleteResult.IdempotencyConflict, CloudArchiveDeleteResult.Unavailable, CloudArchiveDeleteResult.Uncertain, CloudArchiveDeleteResult.Cancelled],
	__empty_constructs__: [CloudArchiveDeleteResult.NotFound, CloudArchiveDeleteResult.IdempotencyConflict, CloudArchiveDeleteResult.Unavailable, CloudArchiveDeleteResult.Uncertain, CloudArchiveDeleteResult.Cancelled]
});

/**
 * Result of one account-scoped verified catalogue query.
 */
export declare namespace CloudArchiveCatalogResult {
	export const __ename__: string;
	export type Page = {_hx_index: 0, value: CatalogPage, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Page: (value: CatalogPage) => CloudArchiveCatalogResult;
	export type Unavailable = {_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Unavailable: Unavailable;
	export type Cancelled = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
	export const Cancelled: Cancelled;
	export type __Construct = typeof Page | typeof Unavailable | typeof Cancelled;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Unavailable | typeof Cancelled;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Result of one account-scoped verified catalogue query.
 */
export type CloudArchiveCatalogResult =
	| CloudArchiveCatalogResult.Page
	| CloudArchiveCatalogResult.Unavailable
	| CloudArchiveCatalogResult.Cancelled
export function CloudArchiveCatalogResult() {}

Register.setHxEnum("gamecarry.cloud.service.CloudArchiveCatalogResult", CloudArchiveCatalogResult);

Object.assign(CloudArchiveCatalogResult, {
	__ename__: "gamecarry.cloud.service.CloudArchiveCatalogResult",
	Page: Object.assign((value: CatalogPage) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult", "value": value}), {_hx_name: "Page", __params__: ["value"]}),
	Unavailable: {_hx_name: "Unavailable", _hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
});

Object.assign(CloudArchiveCatalogResult, {
	__constructs__: [CloudArchiveCatalogResult.Page, CloudArchiveCatalogResult.Unavailable, CloudArchiveCatalogResult.Cancelled],
	__empty_constructs__: [CloudArchiveCatalogResult.Unavailable, CloudArchiveCatalogResult.Cancelled]
});

/**
 * Metadata-store port used by the cloud application service.
 *
 * Implementations must scope every query to `accountId`. `deleteExact` must
 * atomically enforce the expected digest and idempotency command. Archive bytes
 * and provider credentials do not cross this interface.
 */
export interface CloudArchiveStore {
	catalog(accountId: string, cursor: string | null, limit: number, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveCatalogResult>;
	inspectDeletion(command: CloudArchiveDeleteCommand, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveOwnershipResult>;
	deleteExact(command: CloudArchiveDeleteCommand, cancellation: CloudRequestCancellation): globalThis.Promise<CloudArchiveDeleteResult>;
}
export const CloudArchiveStore = function() {};
CloudArchiveStore.__isInterface__ = true;

//# sourceMappingURL=CloudArchiveStore.ts.map
