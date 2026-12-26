import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const LogicalRootId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.LogicalRootId"] =
class LogicalRootId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.LogicalRootId_Impl_"
	}
	get __class__() {
		return LogicalRootId
	}
}

export const GrantRequirementId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.GrantRequirementId"] =
class GrantRequirementId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.GrantRequirementId_Impl_"
	}
	get __class__() {
		return GrantRequirementId
	}
}

export const EffectId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.EffectId"] =
class EffectId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.EffectId_Impl_"
	}
	get __class__() {
		return EffectId
	}
}

export const PlanDigest = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.PlanDigest"] =
class PlanDigest {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.PlanDigest_Impl_"
	}
	get __class__() {
		return PlanDigest
	}
}

export const PathSegment = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.PathSegment"] =
class PathSegment {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.PathSegment_Impl_"
	}
	get __class__() {
		return PathSegment
	}
}

/**
 * Closed glob syntax shared by planning and every future host adapter.
 */
export const GlobSegment =
Register.hxEnums()["gamecarry.contracts.GlobSegment"] =
{
	__ename__: "gamecarry.contracts.GlobSegment",
	Literal: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.GlobSegment", "value": value}), {_hx_name: "Literal", __params__: ["value"]}),
	AnyOneSegment: {_hx_name: "AnyOneSegment", _hx_index: 1, __enum__: "gamecarry.contracts.GlobSegment"},
	RecursiveSegments: {_hx_name: "RecursiveSegments", _hx_index: 2, __enum__: "gamecarry.contracts.GlobSegment"}
}
GlobSegment.__constructs__ = [GlobSegment.Literal, GlobSegment.AnyOneSegment, GlobSegment.RecursiveSegments]
GlobSegment.__empty_constructs__ = [GlobSegment.AnyOneSegment, GlobSegment.RecursiveSegments]

export const AuthorityPlatform = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.AuthorityPlatform"] =
class AuthorityPlatform {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.AuthorityPlatform_Impl_"
	}
	get __class__() {
		return AuthorityPlatform
	}
}


AuthorityPlatform.Windows = "windows"
AuthorityPlatform.MacOs = "macos"
AuthorityPlatform.Linux = "linux"
AuthorityPlatform.Android = "android"
AuthorityPlatform.Ios = "ios"
export const KnownFolderId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.KnownFolderId"] =
class KnownFolderId {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.KnownFolderId_Impl_"
	}
	get __class__() {
		return KnownFolderId
	}
}


KnownFolderId.RoamingAppData = "roamingAppData"
export const NamedEnvironmentId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.NamedEnvironmentId"] =
class NamedEnvironmentId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.NamedEnvironmentId_Impl_"
	}
	get __class__() {
		return NamedEnvironmentId
	}
}

export const PackageDetectorId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.PackageDetectorId"] =
class PackageDetectorId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.PackageDetectorId_Impl_"
	}
	get __class__() {
		return PackageDetectorId
	}
}

export const ProcessIdentityId = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.ProcessIdentityId"] =
class ProcessIdentityId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.ProcessIdentityId_Impl_"
	}
	get __class__() {
		return ProcessIdentityId
	}
}

/**
 * A logical request that trusted host code can resolve after approval.
 */
export const RootLocatorRequest =
Register.hxEnums()["gamecarry.contracts.RootLocatorRequest"] =
{
	__ename__: "gamecarry.contracts.RootLocatorRequest",
	KnownFolder: Object.assign((folder, below) => ({_hx_index: 0, __enum__: "gamecarry.contracts.RootLocatorRequest", "folder": folder, "below": below}), {_hx_name: "KnownFolder", __params__: ["folder", "below"]}),
	NamedEnvironment: Object.assign((id, below) => ({_hx_index: 1, __enum__: "gamecarry.contracts.RootLocatorRequest", "id": id, "below": below}), {_hx_name: "NamedEnvironment", __params__: ["id", "below"]}),
	PackageRoot: Object.assign((id, below) => ({_hx_index: 2, __enum__: "gamecarry.contracts.RootLocatorRequest", "id": id, "below": below}), {_hx_name: "PackageRoot", __params__: ["id", "below"]})
}
RootLocatorRequest.__constructs__ = [RootLocatorRequest.KnownFolder, RootLocatorRequest.NamedEnvironment, RootLocatorRequest.PackageRoot]
RootLocatorRequest.__empty_constructs__ = []

export const RequiredFeature = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.RequiredFeature"] =
class RequiredFeature {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.RequiredFeature_Impl_"
	}
	get __class__() {
		return RequiredFeature
	}
}


RequiredFeature.Sha256 = "sha256"
RequiredFeature.JsonRead = "jsonRead"
RequiredFeature.JsonSelector = "jsonSelector"
RequiredFeature.ZipProjection = "zipProjection"
export const ContainmentRequirement = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.ContainmentRequirement"] =
class ContainmentRequirement {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.ContainmentRequirement_Impl_"
	}
	get __class__() {
		return ContainmentRequirement
	}
}


ContainmentRequirement.NativeHandleRelativeStrict = "nativeHandleRelativeStrict"
ContainmentRequirement.ProviderScopedTree = "providerScopedTree"
ContainmentRequirement.ExactUserSelectedDocument = "exactUserSelectedDocument"
/**
 * Closed host requests. No variant contains a live grant or native path.
 */
export const GrantRequirement =
Register.hxEnums()["gamecarry.contracts.GrantRequirement"] =
{
	__ename__: "gamecarry.contracts.GrantRequirement",
	FilesystemRead: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.GrantRequirement", "value": value}), {_hx_name: "FilesystemRead", __params__: ["value"]}),
	FilesystemWrite: Object.assign((value) => ({_hx_index: 1, __enum__: "gamecarry.contracts.GrantRequirement", "value": value}), {_hx_name: "FilesystemWrite", __params__: ["value"]}),
	ProcessObserve: Object.assign((value) => ({_hx_index: 2, __enum__: "gamecarry.contracts.GrantRequirement", "value": value}), {_hx_name: "ProcessObserve", __params__: ["value"]})
}
GrantRequirement.__constructs__ = [GrantRequirement.FilesystemRead, GrantRequirement.FilesystemWrite, GrantRequirement.ProcessObserve]
GrantRequirement.__empty_constructs__ = []

export const BackupEffect =
Register.hxEnums()["gamecarry.contracts.BackupEffect"] =
{
	__ename__: "gamecarry.contracts.BackupEffect",
	EnumerateTree: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.BackupEffect", "value": value}), {_hx_name: "EnumerateTree", __params__: ["value"]}),
	ReadExact: Object.assign((value) => ({_hx_index: 1, __enum__: "gamecarry.contracts.BackupEffect", "value": value}), {_hx_name: "ReadExact", __params__: ["value"]}),
	ObserveProcess: Object.assign((value) => ({_hx_index: 2, __enum__: "gamecarry.contracts.BackupEffect", "value": value}), {_hx_name: "ObserveProcess", __params__: ["value"]})
}
BackupEffect.__constructs__ = [BackupEffect.EnumerateTree, BackupEffect.ReadExact, BackupEffect.ObserveProcess]
BackupEffect.__empty_constructs__ = []

export const PublicationRequirement = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlan.PublicationRequirement"] =
class PublicationRequirement {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlan.PublicationRequirement_Impl_"
	}
	get __class__() {
		return PublicationRequirement
	}
}


PublicationRequirement.AtomicReplace = "atomicReplace"
PublicationRequirement.JournaledReplace = "journaledReplace"
export const RestoreEffect =
Register.hxEnums()["gamecarry.contracts.RestoreEffect"] =
{
	__ename__: "gamecarry.contracts.RestoreEffect",
	PublishExact: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.RestoreEffect", "value": value}), {_hx_name: "PublishExact", __params__: ["value"]})
}
RestoreEffect.__constructs__ = [RestoreEffect.PublishExact]
RestoreEffect.__empty_constructs__ = []

//# sourceMappingURL=PluginAuthorityPlan.js.map
