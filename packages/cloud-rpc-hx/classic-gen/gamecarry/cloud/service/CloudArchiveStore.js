import {Register} from "../../../genes/Register.js"

/**
 * Result of the read-only ownership check before any delete mutation.
 */
export const CloudArchiveOwnershipResult =
Register.hxEnums()["gamecarry.cloud.service.CloudArchiveOwnershipResult"] =
{
	__ename__: "gamecarry.cloud.service.CloudArchiveOwnershipResult",
	Owned: Object.assign((manifestDigest) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult", "manifestDigest": manifestDigest}), {_hx_name: "Owned", __params__: ["manifestDigest"]}),
	PreviouslyDeleted: Object.assign((observation) => ({_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult", "observation": observation}), {_hx_name: "PreviouslyDeleted", __params__: ["observation"]}),
	NotFound: {_hx_name: "NotFound", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	AccessDenied: {_hx_name: "AccessDenied", _hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	IdempotencyConflict: {_hx_name: "IdempotencyConflict", _hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	Unavailable: {_hx_name: "Unavailable", _hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveOwnershipResult"}
}
CloudArchiveOwnershipResult.__constructs__ = [CloudArchiveOwnershipResult.Owned, CloudArchiveOwnershipResult.PreviouslyDeleted, CloudArchiveOwnershipResult.NotFound, CloudArchiveOwnershipResult.AccessDenied, CloudArchiveOwnershipResult.IdempotencyConflict, CloudArchiveOwnershipResult.Unavailable, CloudArchiveOwnershipResult.Cancelled]
CloudArchiveOwnershipResult.__empty_constructs__ = [CloudArchiveOwnershipResult.NotFound, CloudArchiveOwnershipResult.AccessDenied, CloudArchiveOwnershipResult.IdempotencyConflict, CloudArchiveOwnershipResult.Unavailable, CloudArchiveOwnershipResult.Cancelled]

/**
 * Result of the atomic expected-digest and idempotent delete mutation.
 */
export const CloudArchiveDeleteResult =
Register.hxEnums()["gamecarry.cloud.service.CloudArchiveDeleteResult"] =
{
	__ename__: "gamecarry.cloud.service.CloudArchiveDeleteResult",
	Deleted: Object.assign((observation) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult", "observation": observation}), {_hx_name: "Deleted", __params__: ["observation"]}),
	NotFound: {_hx_name: "NotFound", _hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	DigestConflict: Object.assign((observedManifestDigest) => ({_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult", "observedManifestDigest": observedManifestDigest}), {_hx_name: "DigestConflict", __params__: ["observedManifestDigest"]}),
	IdempotencyConflict: {_hx_name: "IdempotencyConflict", _hx_index: 3, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Unavailable: {_hx_name: "Unavailable", _hx_index: 4, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Uncertain: {_hx_name: "Uncertain", _hx_index: 5, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 6, __enum__: "gamecarry.cloud.service.CloudArchiveDeleteResult"}
}
CloudArchiveDeleteResult.__constructs__ = [CloudArchiveDeleteResult.Deleted, CloudArchiveDeleteResult.NotFound, CloudArchiveDeleteResult.DigestConflict, CloudArchiveDeleteResult.IdempotencyConflict, CloudArchiveDeleteResult.Unavailable, CloudArchiveDeleteResult.Uncertain, CloudArchiveDeleteResult.Cancelled]
CloudArchiveDeleteResult.__empty_constructs__ = [CloudArchiveDeleteResult.NotFound, CloudArchiveDeleteResult.IdempotencyConflict, CloudArchiveDeleteResult.Unavailable, CloudArchiveDeleteResult.Uncertain, CloudArchiveDeleteResult.Cancelled]

/**
 * Result of one account-scoped verified catalogue query.
 */
export const CloudArchiveCatalogResult =
Register.hxEnums()["gamecarry.cloud.service.CloudArchiveCatalogResult"] =
{
	__ename__: "gamecarry.cloud.service.CloudArchiveCatalogResult",
	Page: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult", "value": value}), {_hx_name: "Page", __params__: ["value"]}),
	Unavailable: {_hx_name: "Unavailable", _hx_index: 1, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"},
	Cancelled: {_hx_name: "Cancelled", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudArchiveCatalogResult"}
}
CloudArchiveCatalogResult.__constructs__ = [CloudArchiveCatalogResult.Page, CloudArchiveCatalogResult.Unavailable, CloudArchiveCatalogResult.Cancelled]
CloudArchiveCatalogResult.__empty_constructs__ = [CloudArchiveCatalogResult.Unavailable, CloudArchiveCatalogResult.Cancelled]

export const CloudArchiveStore = function() {};
CloudArchiveStore.__isInterface__ = true;

//# sourceMappingURL=CloudArchiveStore.js.map
