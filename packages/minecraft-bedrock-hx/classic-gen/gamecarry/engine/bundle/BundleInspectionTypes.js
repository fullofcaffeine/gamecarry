import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BundleInspectionProblemKind = Register.hxClasses()["gamecarry.engine.bundle._BundleInspectionTypes.BundleInspectionProblemKind"] =
class BundleInspectionProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.engine.bundle._BundleInspectionTypes.BundleInspectionProblemKind_Impl_"
	}
	get __class__() {
		return BundleInspectionProblemKind
	}
}


BundleInspectionProblemKind.SourceInvalid = "sourceInvalid"
BundleInspectionProblemKind.HostFailed = "hostFailed"
BundleInspectionProblemKind.ArchiveMalformed = "archiveMalformed"
BundleInspectionProblemKind.LimitExceeded = "limitExceeded"
BundleInspectionProblemKind.EntryPathInvalid = "entryPathInvalid"
BundleInspectionProblemKind.EntryDuplicate = "entryDuplicate"
BundleInspectionProblemKind.EntryAliasCollision = "entryAliasCollision"
BundleInspectionProblemKind.EntryKindUnsupported = "entryKindUnsupported"
BundleInspectionProblemKind.EntryCompressionUnsupported = "entryCompressionUnsupported"
BundleInspectionProblemKind.EntryEncrypted = "entryEncrypted"
BundleInspectionProblemKind.EntryNameEncoding = "entryNameEncoding"
BundleInspectionProblemKind.RequiredEntryMissing = "requiredEntryMissing"
BundleInspectionProblemKind.MetadataInvalid = "metadataInvalid"
BundleInspectionProblemKind.MetadataNonCanonical = "metadataNonCanonical"
BundleInspectionProblemKind.ManifestDigestMismatch = "manifestDigestMismatch"
BundleInspectionProblemKind.CreationReceiptMismatch = "creationReceiptMismatch"
BundleInspectionProblemKind.DeclaredEntryMismatch = "declaredEntryMismatch"
/**
 * Stable, redacted rejection. Invalid archive-controlled names are not echoed.
 */
export const BundleInspectionProblem = Register.hxClasses()["gamecarry.engine.bundle.BundleInspectionProblem"] =
class BundleInspectionProblem extends Register.inherits() {
	[Register.new](kind, entryIndex) {
		this.kind = kind;
		this.code = "bundle.inspection." + kind;
		this.entryIndex = entryIndex;
		let tmp;
		switch (kind) {
			case "archiveMalformed":
				tmp = "The source is not a well-formed ZIP archive.";
				break
			case "creationReceiptMismatch":
				tmp = "The manifest does not bind the in-bundle creation receipt.";
				break
			case "declaredEntryMismatch":
				tmp = "The archive entry set does not match the manifest.";
				break
			case "entryAliasCollision":
				tmp = "Two entry paths share the same portable lowercase alias.";
				break
			case "entryCompressionUnsupported":
				tmp = "The bundle uses an unsupported compression method.";
				break
			case "entryDuplicate":
				tmp = "Two central-directory entries use the same path.";
				break
			case "entryEncrypted":
				tmp = "The current bundle format does not accept encrypted ZIP entries.";
				break
			case "entryKindUnsupported":
				tmp = "The bundle contains a directory, link, or special entry.";
				break
			case "entryNameEncoding":
				tmp = "A bundle entry name is not explicitly UTF-8.";
				break
			case "entryPathInvalid":
				tmp = "An archive entry has an unsafe or non-portable path.";
				break
			case "hostFailed":
				tmp = "The host could not inspect the bundle source.";
				break
			case "limitExceeded":
				tmp = "Archive metadata exceeds a reviewed inspection limit.";
				break
			case "manifestDigestMismatch":
				tmp = "The manifest digest entry does not match the manifest bytes.";
				break
			case "metadataInvalid":
				tmp = "Bundle metadata failed its strict versioned codec.";
				break
			case "metadataNonCanonical":
				tmp = "Bundle metadata bytes are not canonical.";
				break
			case "requiredEntryMissing":
				tmp = "A required bundle metadata entry is missing.";
				break
			case "sourceInvalid":
				tmp = "The logical bundle source is invalid.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleInspectionProblem"
	}
	get __class__() {
		return BundleInspectionProblem
	}
}
BundleInspectionProblem.prototype.kind = null;
BundleInspectionProblem.prototype.code = null;
BundleInspectionProblem.prototype.message = null;
BundleInspectionProblem.prototype.entryIndex = null;

export const BundleArchiveReader = function() {};
BundleArchiveReader.__isInterface__ = true;

//# sourceMappingURL=BundleInspectionTypes.js.map
