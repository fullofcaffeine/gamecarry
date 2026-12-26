import {BundleManifestCodec} from "./BundleManifestCodec.js"
import {PluginManifestCodec} from "./PluginManifestCodec.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {Exception} from "../../haxe/Exception.js"
import {HxOverrides} from "../../HxOverrides.js"
import {Std} from "../../Std.js"
import {Reflect as Reflect__1} from "../../Reflect.js"
import {Type} from "../../Type.js"
import {Boot} from "../../js/Boot.js"
import {EReg} from "../../EReg.js"
import {ContractOrdering_Fields_} from "./ContractOrdering.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Strict JSON decoding for GameCarry's shared thin waist.
 *
 * Known major version 1 accepts later minor versions and ignores unknown
 * fields. Known fields are always checked, so extension data cannot weaken the
 * contract that current code consumes.
 *
 * The version-2 bundle path checks currently use the Genes JavaScript runtime
 * for exact Unicode NFC normalization. The Haxe record types contain no host
 * paths or JavaScript framework types.
 */
export const ContractCodec = Register.hxClasses()["gamecarry.contracts.ContractCodec"] =
class ContractCodec {
	static artifact(json) {
		return ContractCodec.decode(json, ContractCodec.readArtifact);
	}
	static installation(json) {
		return ContractCodec.decode(json, ContractCodec.readInstallation);
	}
	static capabilityReport(json) {
		return ContractCodec.decode(json, ContractCodec.readCapabilityReport);
	}
	static backupPlan(json) {
		return ContractCodec.decode(json, ContractCodec.readBackupPlan);
	}
	static restorePlan(json) {
		return ContractCodec.decode(json, ContractCodec.readRestorePlan);
	}
	static operationReceipt(json) {
		return ContractCodec.decode(json, ContractCodec.readOperationReceipt);
	}
	static operationEvent(json) {
		return ContractCodec.decode(json, ContractCodec.readOperationEvent);
	}
	static operationTerminalReceipt(json) {
		return ContractCodec.decode(json, ContractCodec.readOperationTerminalReceipt);
	}
	static bundleManifest(json) {
		return BundleManifestCodec.decodeManifest(json);
	}
	static bundleCreationReceipt(json) {
		return BundleManifestCodec.decodeCreationReceipt(json);
	}
	static bundleVerificationReceipt(json) {
		return BundleManifestCodec.decodeVerificationReceipt(json);
	}
	static bundlePublicationReceipt(json) {
		return BundleManifestCodec.decodePublicationReceipt(json);
	}
	static bundleArchivePath(value) {
		return BundleManifestCodec.archivePath(value);
	}
	static bundleArchivePathAlias(value) {
		return BundleManifestCodec.archivePathAlias(value);
	}
	static bundleLifecycle(value) {
		return BundleManifestCodec.validateLifecycle(value);
	}
	static pluginManifest(json) {
		return PluginManifestCodec.decode(json);
	}
	static encodeArtifact(value) {
		return JSON.stringify(value);
	}
	static encodeInstallation(value) {
		return JSON.stringify(value);
	}
	static encodeCapabilityReport(value) {
		return JSON.stringify(value);
	}
	static encodeBackupPlan(value) {
		return JSON.stringify(value);
	}
	static encodeRestorePlan(value) {
		return JSON.stringify(value);
	}
	static encodeOperationReceipt(value) {
		return JSON.stringify(value);
	}
	static encodeOperationEvent(value) {
		return JSON.stringify(value);
	}
	static encodeOperationTerminalReceipt(value) {
		return JSON.stringify(value);
	}
	static encodeBundleManifest(value) {
		return BundleManifestCodec.encodeManifest(value);
	}
	static encodeBundleCreationReceipt(value) {
		return BundleManifestCodec.encodeCreationReceipt(value);
	}
	static encodeBundleVerificationReceipt(value) {
		return BundleManifestCodec.encodeVerificationReceipt(value);
	}
	static encodeBundlePublicationReceipt(value) {
		return BundleManifestCodec.encodePublicationReceipt(value);
	}
	static bundleManifestDigest(value) {
		return BundleManifestCodec.manifestDigest(value);
	}
	static bundleCreationReceiptDigest(value) {
		return BundleManifestCodec.creationReceiptDigest(value);
	}
	static bundleVerificationReceiptDigest(value) {
		return BundleManifestCodec.verificationReceiptDigest(value);
	}
	static bundlePublicationReceiptDigest(value) {
		return BundleManifestCodec.publicationReceiptDigest(value);
	}
	static encodePluginManifest(value) {
		return JSON.stringify(value);
	}
	static decode(json, reader) {
		let parsed;
		try {
			parsed = JSON.parse(json);
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
		};
		try {
			return ContractDecodeResult.Decoded(reader(parsed, "$"));
		}catch (_g) {
			const _g1 = Exception.caught(_g);
			if (((_g1) instanceof DecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readArtifact(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.artifact"), "id": ContractCodec.nonEmptyField(object, "id", path), "kind": ContractCodec.nonEmptyField(object, "kind", path), "displayName": ContractCodec.nonEmptyField(object, "displayName", path), "source": ContractCodec.readArtifactSource(ContractCodec.required(object, "source", path), "" + path + ".source"), "portability": ContractCodec.enumField(object, "portability", path, ["crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"]), "sensitivity": ContractCodec.enumField(object, "sensitivity", path, ["public", "personal", "sensitive", "secret"]), "consistency": ContractCodec.enumField(object, "consistency", path, ["liveSafe", "quiescenceRecommended", "quiescenceRequired"]), "sizeBytes": ContractCodec.nullableDecimalField(object, "sizeBytes", path)};
	}
	static readInstallation(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.installation"), "id": ContractCodec.nonEmptyField(object, "id", path), "gameId": ContractCodec.nonEmptyField(object, "gameId", path), "edition": ContractCodec.nonEmptyField(object, "edition", path), "platform": ContractCodec.nonEmptyField(object, "platform", path), "channel": ContractCodec.nullableStringField(object, "channel", path), "rootIds": ContractCodec.stringArrayField(object, "rootIds", path), "evidence": ContractCodec.stringArrayField(object, "evidence", path)};
	}
	static readCapabilityReport(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.capability-report"), "platform": ContractCodec.nonEmptyField(object, "platform", path), "generatedAt": ContractCodec.nonEmptyField(object, "generatedAt", path), "capabilities": ContractCodec.arrayField(object, "capabilities", path, ContractCodec.readCapabilityStatus)};
	}
	static readBackupPlan(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.backup-plan"), "operationId": ContractCodec.nonEmptyField(object, "operationId", path), "plugin": ContractCodec.readPluginRef(ContractCodec.required(object, "plugin", path), "" + path + ".plugin"), "source": ContractCodec.readInstallation(ContractCodec.required(object, "source", path), "" + path + ".source"), "artifacts": ContractCodec.arrayField(object, "artifacts", path, ContractCodec.readArtifact), "exclusions": ContractCodec.stringArrayField(object, "exclusions", path), "warnings": ContractCodec.stringArrayField(object, "warnings", path), "requiredCapabilities": ContractCodec.stringArrayField(object, "requiredCapabilities", path), "estimatedBytes": ContractCodec.nullableDecimalField(object, "estimatedBytes", path)};
	}
	static readRestorePlan(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.restore-plan"), "operationId": ContractCodec.nonEmptyField(object, "operationId", path), "bundleId": ContractCodec.nonEmptyField(object, "bundleId", path), "targetInstallationId": ContractCodec.nonEmptyField(object, "targetInstallationId", path), "actions": ContractCodec.arrayField(object, "actions", path, ContractCodec.readRestoreAction), "conflicts": ContractCodec.stringArrayField(object, "conflicts", path), "rollbackRequired": ContractCodec.boolField(object, "rollbackRequired", path), "warnings": ContractCodec.stringArrayField(object, "warnings", path)};
	}
	static readOperationReceipt(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"formatVersion": ContractCodec.readVersion(object, path, "gamecarry.operation-receipt"), "operationId": ContractCodec.nonEmptyField(object, "operationId", path), "planDigest": ContractCodec.nonEmptyField(object, "planDigest", path), "startedAt": ContractCodec.nonEmptyField(object, "startedAt", path), "finishedAt": ContractCodec.nonEmptyField(object, "finishedAt", path), "outcome": ContractCodec.enumField(object, "outcome", path, ["succeeded", "partiallySucceeded", "failed", "cancelled"]), "itemResults": ContractCodec.arrayField(object, "itemResults", path, ContractCodec.readItemReceipt), "warnings": ContractCodec.stringArrayField(object, "warnings", path), "engineVersion": ContractCodec.nonEmptyField(object, "engineVersion", path), "plugin": ContractCodec.readPluginRef(ContractCodec.required(object, "plugin", path), "" + path + ".plugin")};
	}
	static readOperationEvent(value, path) {
		const object = ContractCodec.expectObject(value, path);
		const formatVersion = ContractCodec.readVersion(object, path, "gamecarry.operation-event");
		const sequence = ContractCodec.positiveIntField(object, "sequence", path);
		const phase = ContractCodec.enumField(object, "phase", path, ["started", "reading", "writing", "hashing", "verifying", "publishing", "handingOff", "terminal"]);
		const completedBytes = ContractCodec.unsigned64Field(object, "completedBytes", path);
		const totalBytes = ContractCodec.nullableUnsigned64Field(object, "totalBytes", path);
		if (totalBytes != null && ContractCodec.compareUnsignedDecimal(completedBytes, totalBytes) > 0) {
			ContractCodec.reject("operation.bytes.range", "" + path + ".completedBytes", "Completed bytes exceed the declared total.");
		};
		const terminal = ContractCodec.nullableOperationTerminal(object, "terminal", path);
		if (phase == "terminal" != (terminal != null)) {
			ContractCodec.reject("operation.terminal.shape", "" + path + ".terminal", "Only the terminal phase carries terminal receipt evidence.");
		};
		return {"formatVersion": formatVersion, "operationId": ContractCodec.identifierField(object, "operationId", path), "sequence": sequence, "phase": phase, "itemId": ContractCodec.nullableIdentifierField(object, "itemId", path), "completedBytes": completedBytes, "totalBytes": totalBytes, "terminal": terminal};
	}
	static readOperationTerminalReceipt(value, path) {
		const object = ContractCodec.expectObject(value, path);
		const formatVersion = ContractCodec.readVersion(object, path, "gamecarry.operation-terminal-receipt");
		const status = ContractCodec.enumField(object, "status", path, ["completed", "cancelled", "failed", "handoffStarted", "userConfirmationRequired"]);
		const completedBytes = ContractCodec.unsigned64Field(object, "completedBytes", path);
		const totalBytes = ContractCodec.nullableUnsigned64Field(object, "totalBytes", path);
		if (totalBytes != null && ContractCodec.compareUnsignedDecimal(completedBytes, totalBytes) > 0) {
			ContractCodec.reject("operation.bytes.range", "" + path + ".completedBytes", "Completed bytes exceed the declared total.");
		};
		const resultReceipt = ContractCodec.nullableReceiptReference(object, "resultReceipt", path);
		switch (status) {
			case "cancelled":case "failed":
				if (resultReceipt != null) {
					ContractCodec.reject("operation.result.receipt", "" + path + ".resultReceipt", "Cancellation and failure must not claim a completed domain result.");
				};
				break
			case "completed":case "handoffStarted":case "userConfirmationRequired":
				if (resultReceipt == null) {
					ContractCodec.reject("operation.result.receipt", "" + path + ".resultReceipt", "This terminal status requires exact domain receipt evidence.");
				};
				break
			default:
		};
		const issueCodes = ContractCodec.identifierArrayField(object, "issueCodes", path);
		if (status == "completed" && issueCodes.length != 0) {
			ContractCodec.reject("operation.completed.issues", "" + path + ".issueCodes", "A completed operation cannot carry issue codes.");
		};
		if (status == "failed" && issueCodes.length == 0) {
			ContractCodec.reject("operation.failed.issues", "" + path + ".issueCodes", "A failed operation requires at least one issue code.");
		};
		const startedAt = ContractCodec.timestampField(object, "startedAt", path);
		const finishedAt = ContractCodec.timestampField(object, "finishedAt", path);
		const _g = BundleManifestCodec.timestampNotBefore(finishedAt, startedAt);
		switch (_g._hx_index) {
			case 0:
				if (!_g.value) {
					ContractCodec.reject("operation.time-order", "" + path + ".finishedAt", "The finish time must not be before the start time.");
				};
				break
			case 1:
				const error = _g.error;
				ContractCodec.reject(error.code, "" + path + ".finishedAt", error.message);
				break
		};
		return {"formatVersion": formatVersion, "receiptId": ContractCodec.identifierField(object, "receiptId", path), "operationId": ContractCodec.identifierField(object, "operationId", path), "startedAt": startedAt, "finishedAt": finishedAt, "finalSequence": ContractCodec.positiveIntField(object, "finalSequence", path), "status": status, "completedBytes": completedBytes, "totalBytes": totalBytes, "resultReceipt": resultReceipt, "issueCodes": issueCodes};
	}
	static nullableOperationTerminal(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		};
		const terminal = ContractCodec.expectObject(value, "" + path + "." + name);
		return {"status": ContractCodec.enumField(terminal, "status", "" + path + "." + name, ["completed", "cancelled", "failed", "handoffStarted", "userConfirmationRequired"]), "receipt": ContractCodec.readReceiptReference(ContractCodec.required(terminal, "receipt", "" + path + "." + name), "" + path + "." + name + ".receipt")};
	}
	static nullableReceiptReference(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		} else {
			return ContractCodec.readReceiptReference(value, "" + path + "." + name);
		};
	}
	static readReceiptReference(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"receiptId": ContractCodec.identifierField(object, "receiptId", path), "receiptDigest": ContractCodec.digestField(object, "receiptDigest", path)};
	}
	static readArtifactSource(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"rootId": ContractCodec.nonEmptyField(object, "rootId", path), "relativePath": ContractCodec.nonEmptyField(object, "relativePath", path)};
	}
	static readCapabilityStatus(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"id": ContractCodec.nonEmptyField(object, "id", path), "available": ContractCodec.boolField(object, "available", path), "reason": ContractCodec.nullableStringField(object, "reason", path)};
	}
	static readPluginRef(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"id": ContractCodec.nonEmptyField(object, "id", path), "version": ContractCodec.nonEmptyField(object, "version", path)};
	}
	static readRestoreAction(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"artifactId": ContractCodec.nonEmptyField(object, "artifactId", path), "mechanism": ContractCodec.enumField(object, "mechanism", path, ["directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"]), "destinationRootId": ContractCodec.nonEmptyField(object, "destinationRootId", path)};
	}
	static readItemReceipt(value, path) {
		const object = ContractCodec.expectObject(value, path);
		return {"itemId": ContractCodec.nonEmptyField(object, "itemId", path), "outcome": ContractCodec.enumField(object, "outcome", path, ["succeeded", "partiallySucceeded", "failed", "cancelled"]), "message": ContractCodec.nullableStringField(object, "message", path)};
	}
	static readVersion(object, path, expectedSchema) {
		const version = ContractCodec.nonEmptyField(object, "formatVersion", path);
		const separator = version.lastIndexOf("@");
		if (separator <= 0 || HxOverrides.substr(version, 0, separator) != expectedSchema) {
			ContractCodec.reject("version.schema", "" + path + ".formatVersion", "Expected schema \"" + expectedSchema + "\".");
		};
		const components = HxOverrides.substr(version, separator + 1, null).split(".");
		if (components.length > 2 || components.length == 0 || !ContractCodec.canonicalDigits(components[0])) {
			ContractCodec.reject("version.syntax", "" + path + ".formatVersion", "Expected @<major> or @<major>.<minor>.");
		};
		const major = Std.parseInt(components[0]);
		if (major != 1) {
			ContractCodec.reject("version.major", "" + path + ".formatVersion", "Unsupported major version " + components[0] + ".");
		};
		if (components.length == 2 && !ContractCodec.canonicalDigits(components[1])) {
			ContractCodec.reject("version.syntax", "" + path + ".formatVersion", "Minor version must be a canonical non-negative integer.");
		};
		return version;
	}
	static canonicalDigits(value) {
		if (value.length == 0 || value.length > 1 && value.charAt(0) == "0") {
			return false;
		};
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code < 48 || code > 57) {
				return false;
			};
		};
		return true;
	}
	static expectObject(value, path) {
		if (value == null || !Reflect__1.isObject(value) || ((value) instanceof Array)) {
			ContractCodec.reject("field.object", path, "Expected an object.");
		};
		return value;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			ContractCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Reflect__1.field(object, name);
	}
	static nonEmptyField(object, name, path) {
		return ContractCodec.nonEmptyString(ContractCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		if (typeof(value) != "string" || value.length == 0) {
			ContractCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return value;
	}
	static nullableStringField(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		};
		return ContractCodec.nonEmptyString(value, "" + path + "." + name);
	}
	static boolField(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (typeof(value) != "boolean") {
			ContractCodec.reject("field.boolean", "" + path + "." + name, "Expected a boolean.");
		};
		return value;
	}
	static positiveIntField(object, name, path) {
		const value = ContractCodec.nonNegativeIntField(object, name, path);
		if (value == 0) {
			ContractCodec.reject("field.integer", "" + path + "." + name, "Expected a positive integer.");
		};
		return value;
	}
	static nonNegativeIntField(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		let result;
		switch (Type["typeof"](value)._hx_index) {
			case 1:
				result = Boot.__cast(value, "$hxCoreType__Int");
				break
			case 2:
				const number = value;
				if (!(isFinite)(number) || Math.floor(number) != number) {
					ContractCodec.reject("field.integer", "" + path + "." + name, "Expected an integer.");
				};
				result = number | 0;
				break
			default:
			result = ContractCodec.reject("field.integer", "" + path + "." + name, "Expected an integer.");
		};
		if (result < 0) {
			ContractCodec.reject("field.integer", "" + path + "." + name, "Expected a non-negative integer.");
		};
		return result;
	}
	static enumField(object, name, path, allowed) {
		const value = ContractCodec.nonEmptyField(object, name, path);
		if (allowed.indexOf(value) < 0) {
			ContractCodec.reject("field.enum", "" + path + "." + name, "Unsupported value \"" + value + "\".");
		};
		return value;
	}
	static nullableDecimalField(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		};
		return ContractCodec.decimalString(value, "" + path + "." + name);
	}
	static identifierField(object, name, path) {
		return ContractCodec.identifierString(ContractCodec.required(object, name, path), "" + path + "." + name);
	}
	static nullableIdentifierField(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		} else {
			return ContractCodec.identifierString(value, "" + path + "." + name);
		};
	}
	static identifierString(value, path) {
		const text = ContractCodec.nonEmptyString(value, path);
		const _g = BundleManifestCodec.identifier(text);
		switch (_g._hx_index) {
			case 0:
				const owned = _g.value;
				return owned;
				break
			case 1:
				const error = _g.error;
				return ContractCodec.reject(error.code, path, error.message);
				break
		};
	}
	static timestampField(object, name, path) {
		const text = ContractCodec.nonEmptyField(object, name, path);
		const _g = BundleManifestCodec.timestamp(text);
		switch (_g._hx_index) {
			case 0:
				const owned = _g.value;
				return owned;
				break
			case 1:
				const error = _g.error;
				return ContractCodec.reject(error.code, "" + path + "." + name, error.message);
				break
		};
	}
	static digestField(object, name, path) {
		const value = ContractCodec.nonEmptyField(object, name, path);
		if (!new EReg("^sha256:[0-9a-f]{64}$", "").match(value)) {
			ContractCodec.reject("field.digest", "" + path + "." + name, "Expected a lowercase SHA-256 digest.");
		};
		return value;
	}
	static unsigned64Field(object, name, path) {
		return ContractCodec.unsigned64String(ContractCodec.required(object, name, path), "" + path + "." + name);
	}
	static nullableUnsigned64Field(object, name, path) {
		const value = ContractCodec.required(object, name, path);
		if (value == null) {
			return null;
		} else {
			return ContractCodec.unsigned64String(value, "" + path + "." + name);
		};
	}
	static unsigned64String(value, path) {
		const text = ContractCodec.decimalString(value, path);
		if (ContractCodec.compareUnsignedDecimal(text, "18446744073709551615") > 0) {
			ContractCodec.reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
		};
		return text;
	}
	static compareUnsignedDecimal(left, right) {
		if (left.length < right.length) {
			return -1;
		} else if (left.length > right.length) {
			return 1;
		} else {
			return ContractOrdering_Fields_.compareStrings(left, right);
		};
	}
	static identifierArrayField(object, name, path) {
		const values = ContractCodec.arrayField(object, name, path, ContractCodec.identifierString);
		const seen = new StringMap();
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			const value = values[index];
			if (seen.exists(value)) {
				ContractCodec.reject("field.duplicate", "" + path + "." + name + "[" + index + "]", "Duplicate identifier \"" + value + "\".");
			};
			seen.set(value, true);
		};
		return values;
	}
	static decimalString(value, path) {
		if (typeof(value) != "string" || !ContractCodec.canonicalDigits(value)) {
			ContractCodec.reject("field.decimal-string", path, "Expected canonical unsigned base-10 text.");
		};
		return value;
	}
	static stringArrayField(object, name, path) {
		return ContractCodec.arrayField(object, name, path, function (value, itemPath) {
			return ContractCodec.nonEmptyString(value, itemPath);
		});
	}
	static arrayField(object, name, path, reader) {
		const value = ContractCodec.required(object, name, path);
		if (!((value) instanceof Array)) {
			ContractCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		const result = [];
		const values = value;
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			result.push(reader(values[index], "" + path + "." + name + "[" + index + "]"));
		};
		return result;
	}
	static reject(code, path, message) {
		throw new DecodeAbort(new ContractDecodeError(code, path, message));
	}
	static get __name__() {
		return "gamecarry.contracts.ContractCodec"
	}
	get __class__() {
		return ContractCodec
	}
}


ContractCodec.ARTIFACT_VERSION = "gamecarry.artifact@1"
ContractCodec.INSTALLATION_VERSION = "gamecarry.installation@1"
ContractCodec.CAPABILITY_REPORT_VERSION = "gamecarry.capability-report@1"
ContractCodec.BACKUP_PLAN_VERSION = "gamecarry.backup-plan@1"
ContractCodec.RESTORE_PLAN_VERSION = "gamecarry.restore-plan@1"
ContractCodec.OPERATION_RECEIPT_VERSION = "gamecarry.operation-receipt@1"
ContractCodec.OPERATION_EVENT_VERSION = "gamecarry.operation-event@1"
ContractCodec.OPERATION_TERMINAL_RECEIPT_VERSION = "gamecarry.operation-terminal-receipt@1"
ContractCodec.BUNDLE_MANIFEST_VERSION = "gamecarry.bundle-manifest@2"
ContractCodec.BUNDLE_CREATION_RECEIPT_VERSION = "gamecarry.bundle-creation-receipt@1"
ContractCodec.BUNDLE_VERIFICATION_RECEIPT_VERSION = "gamecarry.bundle-verification-receipt@1"
ContractCodec.BUNDLE_PUBLICATION_RECEIPT_VERSION = "gamecarry.bundle-publication-receipt@1"
ContractCodec.PLUGIN_MANIFEST_VERSION = "gamecarry.plugin@1"
export const DecodeAbort = Register.hxClasses()["gamecarry.contracts._ContractCodec.DecodeAbort"] =
class DecodeAbort extends Register.inherits(Exception) {
	[Register.new](error) {
		super[Register.new](error.toString());
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._ContractCodec.DecodeAbort"
	}
	static get __super__() {
		return Exception
	}
	get __class__() {
		return DecodeAbort
	}
}
DecodeAbort.prototype.error = null;

//# sourceMappingURL=ContractCodec.js.map
