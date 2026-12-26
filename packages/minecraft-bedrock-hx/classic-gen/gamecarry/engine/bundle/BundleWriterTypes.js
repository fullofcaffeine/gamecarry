import {BundleManifestCodec} from "../../contracts/BundleManifestCodec.js"
import {Exception} from "../../../haxe/Exception.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BundleWriteProblemKind = Register.hxClasses()["gamecarry.engine.bundle._BundleWriterTypes.BundleWriteProblemKind"] =
class BundleWriteProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.engine.bundle._BundleWriterTypes.BundleWriteProblemKind_Impl_"
	}
	get __class__() {
		return BundleWriteProblemKind
	}
}


BundleWriteProblemKind.RequestInvalid = "requestInvalid"
BundleWriteProblemKind.SourceMissing = "sourceMissing"
BundleWriteProblemKind.SourceFailed = "sourceFailed"
BundleWriteProblemKind.SourceChanged = "sourceChanged"
BundleWriteProblemKind.DestinationFailed = "destinationFailed"
BundleWriteProblemKind.ArchiveFailed = "archiveFailed"
BundleWriteProblemKind.Cancelled = "cancelled"
export const BundleWriteProblem = Register.hxClasses()["gamecarry.engine.bundle.BundleWriteProblem"] =
class BundleWriteProblem extends Register.inherits() {
	[Register.new](kind) {
		this.kind = kind;
		this.code = "bundle.write." + kind;
		let tmp;
		switch (kind) {
			case "archiveFailed":
				tmp = "The ZIP writer could not close the bundle candidate.";
				break
			case "cancelled":
				tmp = "Bundle creation was cancelled before a candidate closed.";
				break
			case "destinationFailed":
				tmp = "The partial destination could not accept the bundle.";
				break
			case "requestInvalid":
				tmp = "The bundle writer request is invalid.";
				break
			case "sourceChanged":
				tmp = "Payload bytes do not match the reviewed manifest.";
				break
			case "sourceFailed":
				tmp = "A payload source could not be read.";
				break
			case "sourceMissing":
				tmp = "A declared payload source is missing.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleWriteProblem"
	}
	get __class__() {
		return BundleWriteProblem
	}
}
BundleWriteProblem.prototype.kind = null;
BundleWriteProblem.prototype.code = null;
BundleWriteProblem.prototype.message = null;

export const BundlePayloadReader = function() {};
BundlePayloadReader.__isInterface__ = true;

export const BundlePayloadSource = function() {};
BundlePayloadSource.__isInterface__ = true;

/**
 * Creates one cancellation identity whose requested state cannot be reset.
 */
export const BundleWriteCancellationToken = Register.hxClasses()["gamecarry.engine.bundle.BundleWriteCancellationToken"] =
class BundleWriteCancellationToken {
	static create() {
		let requested = false;
		const token = {"requestCancellation": function () {
			requested = true;
		}, "isRequested": function () {
			return requested;
		}};
		return Object.freeze(token);
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleWriteCancellationToken"
	}
	get __class__() {
		return BundleWriteCancellationToken
	}
}

/**
 * Validated writer snapshot. An effect adapter must revalidate it at entry.
 */
export const BundleWritePlan = Register.hxClasses()["gamecarry.engine.bundle.BundleWritePlan"] =
class BundleWritePlan extends Register.inherits() {
	[Register.new](compression, manifest, creationReceipt, payloads) {
		this.compression = compression;
		this.ownedManifest = manifest;
		this.ownedCreationReceipt = creationReceipt;
		this.ownedPayloads = payloads;
	}
	manifest() {
		return BundleWritePlan.requireManifestCopy(this.ownedManifest);
	}
	creationReceipt() {
		return BundleWritePlan.requireCreationCopy(this.ownedCreationReceipt);
	}
	payloads() {
		const _g = [];
		let _g1 = 0;
		const _g2 = this.ownedPayloads;
		while (_g1 < _g2.length) {
			const entry = _g2[_g1];
			++_g1;
			_g.push({"archivePath": entry.archivePath, "sizeBytes": entry.sizeBytes, "sha256": entry.sha256});
		};
		return _g;
	}
	static requireManifestCopy(value) {
		const _g = BundleManifestCodec.decodeManifest(BundleManifestCodec.encodeManifest(value));
		switch (_g._hx_index) {
			case 0:
				const copy = _g.value;
				return copy;
				break
			case 1:
				const _g1 = _g.error;
				throw Exception.thrown("A validated bundle manifest could not be copied.");
				break
		};
	}
	static requireCreationCopy(value) {
		const _g = BundleManifestCodec.decodeCreationReceipt(BundleManifestCodec.encodeCreationReceipt(value));
		switch (_g._hx_index) {
			case 0:
				const copy = _g.value;
				return copy;
				break
			case 1:
				const _g1 = _g.error;
				throw Exception.thrown("A validated creation receipt could not be copied.");
				break
		};
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleWritePlan"
	}
	get __class__() {
		return BundleWritePlan
	}
}
BundleWritePlan.prototype.compression = null;
BundleWritePlan.prototype.ownedManifest = null;
BundleWritePlan.prototype.ownedCreationReceipt = null;
BundleWritePlan.prototype.ownedPayloads = null;

//# sourceMappingURL=BundleWriterTypes.js.map
