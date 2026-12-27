import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BundleVerificationClock = function() {};
BundleVerificationClock.__isInterface__ = true;

export const BundleVerificationProblemKind = Register.hxClasses()["gamecarry.engine.bundle._BundleVerificationTypes.BundleVerificationProblemKind"] =
class BundleVerificationProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.engine.bundle._BundleVerificationTypes.BundleVerificationProblemKind_Impl_"
	}
	get __class__() {
		return BundleVerificationProblemKind
	}
}


BundleVerificationProblemKind.RequestInvalid = "requestInvalid"
BundleVerificationProblemKind.HostFailed = "hostFailed"
BundleVerificationProblemKind.ArchiveInvalid = "archiveInvalid"
BundleVerificationProblemKind.ObservationInvalid = "observationInvalid"
BundleVerificationProblemKind.ArchiveChanged = "archiveChanged"
BundleVerificationProblemKind.UnexpectedBundle = "unexpectedBundle"
BundleVerificationProblemKind.Cancelled = "cancelled"
BundleVerificationProblemKind.ReceiptPublicationFailed = "receiptPublicationFailed"
BundleVerificationProblemKind.ReceiptPublicationMismatch = "receiptPublicationMismatch"
/**
 * Stable public problem with no native pathname or host error text.
 */
export const BundleVerificationProblem = Register.hxClasses()["gamecarry.engine.bundle.BundleVerificationProblem"] =
class BundleVerificationProblem extends Register.inherits() {
	[Register.new](kind) {
		this.kind = kind;
		this.code = "bundle.verification." + kind;
		let tmp;
		switch (kind) {
			case "archiveChanged":
				tmp = "The bundle changed while verification was active.";
				break
			case "archiveInvalid":
				tmp = "The source is not a valid Game Portable Bundle.";
				break
			case "cancelled":
				tmp = "Bundle verification was cancelled.";
				break
			case "hostFailed":
				tmp = "The host could not read the bundle.";
				break
			case "observationInvalid":
				tmp = "The native verification observation is invalid.";
				break
			case "receiptPublicationFailed":
				tmp = "The verification receipt was not durably published.";
				break
			case "receiptPublicationMismatch":
				tmp = "Published receipt bytes do not match the verified candidate.";
				break
			case "requestInvalid":
				tmp = "The verification request is invalid.";
				break
			case "unexpectedBundle":
				tmp = "The file is not the bundle that the caller expected.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleVerificationProblem"
	}
	get __class__() {
		return BundleVerificationProblem
	}
}
BundleVerificationProblem.prototype.kind = null;
BundleVerificationProblem.prototype.code = null;
BundleVerificationProblem.prototype.message = null;

export const BundleVerificationProgressObserver = function() {};
BundleVerificationProgressObserver.__isInterface__ = true;

export const BundleVerificationReader = function() {};
BundleVerificationReader.__isInterface__ = true;

export const BundleVerificationReceiptPublisher = function() {};
BundleVerificationReceiptPublisher.__isInterface__ = true;

/**
 * Creates one frozen request-local token whose requested state cannot reset.
 */
export const BundleVerificationCancellationToken = Register.hxClasses()["gamecarry.engine.bundle.BundleVerificationCancellationToken"] =
class BundleVerificationCancellationToken {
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
		return "gamecarry.engine.bundle.BundleVerificationCancellationToken"
	}
	get __class__() {
		return BundleVerificationCancellationToken
	}
}

//# sourceMappingURL=BundleVerificationTypes.js.map
