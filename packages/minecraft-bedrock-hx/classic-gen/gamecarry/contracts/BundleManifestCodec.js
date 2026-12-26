import {EReg} from "../../EReg.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {Exception} from "../../haxe/Exception.js"
import {TextDigest_Fields_} from "./TextDigest.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {ContractOrdering_Fields_} from "./ContractOrdering.js"
import {UnknownNarrow} from "../../genes/ts/UnknownNarrow.js"
import {HxOverrides} from "../../HxOverrides.js"
import {StringTools} from "../../StringTools.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Strict codec for immutable `.gpb` metadata and its three receipt stages.
 *
 * The manifest is closed and canonical. Payload lists are sorted before output,
 * and every cross-reference is checked. Post-close evidence is deliberately a
 * different contract, so an open archive cannot claim verification or
 * publication.
 */
export const BundleManifestCodec = Register.hxClasses()["gamecarry.contracts.BundleManifestCodec"] =
class BundleManifestCodec {

	/**
	 * True if Windows opens a device for this name, with or without an extension.
	 * The storage names and the folder reader use the same rule as the manifest.
	 */
	static isWindowsDeviceName(name) {
		return BundleManifestCodec.WINDOWS_DEVICE.match(name);
	}
	static decodeManifest(json) {
		return BundleManifestCodec.decode(json, BundleManifestCodec.readManifest);
	}
	static decodeCreationReceipt(json) {
		return BundleManifestCodec.decode(json, BundleManifestCodec.readCreationReceipt);
	}
	static decodeVerificationReceipt(json) {
		return BundleManifestCodec.decode(json, BundleManifestCodec.readVerificationReceipt);
	}
	static decodePublicationReceipt(json) {
		return BundleManifestCodec.decode(json, BundleManifestCodec.readPublicationReceipt);
	}

	/**
	 * Validates one archive-relative path with the same rules as the manifest.
	 */
	static archivePath(value) {
		try {
			BundleManifestCodec.validateRelativePath(value, "$", false);
			return ContractDecodeResult.Decoded(value);
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Validates one canonical identifier with the same rules as bundle records.
	 */
	static identifier(value) {
		try {
			BundleManifestCodec.validateIdentifier(value, "$");
			return ContractDecodeResult.Decoded(value);
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Validates one canonical UTC timestamp with the same rules as receipts.
	 */
	static timestamp(value) {
		try {
			BundleManifestCodec.validateTimestamp(value, "$");
			return ContractDecodeResult.Decoded(value);
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Validates one payload digest with the same rules as the manifest.
	 */
	static payloadDigest(value) {
		try {
			BundleManifestCodec.validateDigest(value, "$");
			return ContractDecodeResult.Decoded(value);
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Compares two validated canonical UTC timestamps without target date APIs.
	 */
	static timestampNotBefore(value, baseline) {
		const _g = BundleManifestCodec.timestamp(value);
		const _g1 = BundleManifestCodec.timestamp(baseline);
		switch (_g._hx_index) {
			case 0:
				const _g2 = _g.value;
				switch (_g1._hx_index) {
					case 0:
						const ownedBaseline = _g1.value;
						const ownedValue = _g2;
						return ContractDecodeResult.Decoded(BundleManifestCodec.compareTimestamp(ownedValue, ownedBaseline) >= 0);
						break
					case 1:
						const error = _g1.error;
						return ContractDecodeResult.Rejected(error);
						break
				};
				break
			case 1:
				const error1 = _g.error;
				return ContractDecodeResult.Rejected(error1);
				break
		};
	}

	/**
	 * Copies one typed creation receipt through its strict reader.
	 *
	 * A planner needs the receipt digest before a manifest exists. This call
	 * reports an invalid value as data, so the digest call cannot throw.
	 */
	static checkedCreationReceipt(value) {
		try {
			return ContractDecodeResult.Decoded(BundleManifestCodec.readCreationReceipt(BundleManifestCodec.creationReceiptWire(BundleManifestCodec.normalizeCreationReceipt(value)), "$"));
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Adds payload sizes with the same exact rules as the manifest totals.
	 */
	static totalPayloadBytes(sizes) {
		try {
			let total = "0";
			let _g = 0;
			const _g1 = sizes.length;
			while (_g < _g1) {
				const index = _g++;
				BundleManifestCodec.validateDecimal(sizes[index], "$[" + index + "]");
				total = BundleManifestCodec.addDecimal(total, sizes[index]);
			};
			return ContractDecodeResult.Decoded(total);
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}

	/**
	 * Returns the portable NFC-plus-lowercase collision key for a valid path.
	 */
	static archivePathAlias(value) {
		const _g = BundleManifestCodec.archivePath(value);
		switch (_g._hx_index) {
			case 0:
				const path = _g.value;
				return ContractDecodeResult.Decoded(path.toLowerCase());
				break
			case 1:
				const error = _g.error;
				return ContractDecodeResult.Rejected(error);
				break
		};
	}
	static encodeManifest(value) {
		const normalized = BundleManifestCodec.normalizeManifest(value);
		const validated = BundleManifestCodec.readManifest(BundleManifestCodec.manifestWire(normalized), "$");
		return JSON.stringify(BundleManifestCodec.manifestWire(validated));
	}
	static encodeCreationReceipt(value) {
		const normalized = BundleManifestCodec.normalizeCreationReceipt(value);
		const validated = BundleManifestCodec.readCreationReceipt(BundleManifestCodec.creationReceiptWire(normalized), "$");
		return JSON.stringify(BundleManifestCodec.creationReceiptWire(validated));
	}
	static encodeVerificationReceipt(value) {
		const normalized = BundleManifestCodec.normalizeVerificationReceipt(value);
		const validated = BundleManifestCodec.readVerificationReceipt(BundleManifestCodec.verificationReceiptWire(normalized), "$");
		return JSON.stringify(BundleManifestCodec.verificationReceiptWire(validated));
	}
	static encodePublicationReceipt(value) {
		const normalized = BundleManifestCodec.normalizePublicationReceipt(value);
		const validated = BundleManifestCodec.readPublicationReceipt(BundleManifestCodec.publicationReceiptWire(normalized), "$");
		return JSON.stringify(BundleManifestCodec.publicationReceiptWire(validated));
	}

	/**
	 * Digest stored in `gamecarry/manifest.sha256`, outside `manifest.json`.
	 */
	static manifestDigest(value) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(BundleManifestCodec.encodeManifest(value));
	}

	/**
	 * Canonical identity referenced by the manifest before the archive closes.
	 */
	static creationReceiptDigest(value) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(BundleManifestCodec.encodeCreationReceipt(value));
	}

	/**
	 * Canonical identity referenced by a later publication receipt.
	 */
	static verificationReceiptDigest(value) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(BundleManifestCodec.encodeVerificationReceipt(value));
	}

	/**
	 * Canonical identity for storage or audit systems that retain publication evidence.
	 */
	static publicationReceiptDigest(value) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(BundleManifestCodec.encodePublicationReceipt(value));
	}

	/**
	 * Validates one complete or partial bundle lifecycle as a connected chain.
	 *
	 * Each input is first copied through its strict codec. Cross-record checks
	 * then use only those owned snapshots and their canonical digests.
	 */
	static validateLifecycle(value) {
		try {
			const manifest = BundleManifestCodec.readManifest(BundleManifestCodec.manifestWire(BundleManifestCodec.normalizeManifest(value.manifest)), "$.manifest");
			const creation = BundleManifestCodec.readCreationReceipt(BundleManifestCodec.creationReceiptWire(BundleManifestCodec.normalizeCreationReceipt(value.creationReceipt)), "$.creationReceipt");
			let verification;
			const _g = value.verificationReceipt;
			if (_g == null) {
				verification = null;
			} else {
				const receipt = _g;
				verification = BundleManifestCodec.readVerificationReceipt(BundleManifestCodec.verificationReceiptWire(BundleManifestCodec.normalizeVerificationReceipt(receipt)), "$.verificationReceipt");
			};
			let publication;
			const _g1 = value.publicationReceipt;
			if (_g1 == null) {
				publication = null;
			} else {
				const receipt = _g1;
				publication = BundleManifestCodec.readPublicationReceipt(BundleManifestCodec.publicationReceiptWire(BundleManifestCodec.normalizePublicationReceipt(receipt)), "$.publicationReceipt");
			};
			BundleManifestCodec.validateLifecycleLinks(manifest, creation, verification, publication);
			return ContractDecodeResult.Decoded({"manifest": manifest, "creationReceipt": creation, "verificationReceipt": verification, "publicationReceipt": publication});
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static digestText(value) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(value);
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
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof BundleDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readManifest(value, path) {
		const object = BundleManifestCodec.versionedObject(value, path, "gamecarry.bundle-manifest", "2", ["formatVersion", "bundleId", "createdAt", "engineVersion", "source", "plugin", "backupMode", "artifacts", "exclusions", "warnings", "provenance", "creationReceipt", "integrity"]);
		const manifest = {"formatVersion": "gamecarry.bundle-manifest@2", "bundleId": BundleManifestCodec.identifierField(object, "bundleId", path), "createdAt": BundleManifestCodec.timestampField(object, "createdAt", path), "engineVersion": BundleManifestCodec.semanticVersionField(object, "engineVersion", path), "source": BundleManifestCodec.readSource(BundleManifestCodec.required(object, "source", path), "" + path + ".source"), "plugin": BundleManifestCodec.readPlugin(BundleManifestCodec.required(object, "plugin", path), "" + path + ".plugin"), "backupMode": BundleManifestCodec.backupModeField(object, "backupMode", path), "artifacts": BundleManifestCodec.arrayField(object, "artifacts", path, BundleManifestCodec.readArtifact), "exclusions": BundleManifestCodec.arrayField(object, "exclusions", path, BundleManifestCodec.readExclusion), "warnings": BundleManifestCodec.arrayField(object, "warnings", path, BundleManifestCodec.readWarning), "provenance": BundleManifestCodec.readProvenance(BundleManifestCodec.required(object, "provenance", path), "" + path + ".provenance"), "creationReceipt": BundleManifestCodec.readCreationReference(BundleManifestCodec.required(object, "creationReceipt", path), "" + path + ".creationReceipt"), "integrity": BundleManifestCodec.readIntegrity(BundleManifestCodec.required(object, "integrity", path), "" + path + ".integrity")};
		BundleManifestCodec.validateManifest(manifest, path);
		return BundleManifestCodec.normalizeManifest(manifest);
	}
	static readSource(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["installationId", "gameId", "edition", "gameVersion", "channel", "platform"]);
		return {"installationId": BundleManifestCodec.identifierField(object, "installationId", path), "gameId": BundleManifestCodec.identifierField(object, "gameId", path), "edition": BundleManifestCodec.identifierField(object, "edition", path), "gameVersion": BundleManifestCodec.nullableStringField(object, "gameVersion", path), "channel": BundleManifestCodec.nullableIdentifierField(object, "channel", path), "platform": BundleManifestCodec.platformField(object, "platform", path)};
	}
	static readPlugin(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["id", "version", "digest"]);
		return {"id": BundleManifestCodec.identifierField(object, "id", path), "version": BundleManifestCodec.semanticVersionField(object, "version", path), "digest": BundleManifestCodec.digestField(object, "digest", path)};
	}
	static readProvenance(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["planDigest", "sourceObservationDigest", "implementationDigest"]);
		return {"planDigest": BundleManifestCodec.digestField(object, "planDigest", path), "sourceObservationDigest": BundleManifestCodec.digestField(object, "sourceObservationDigest", path), "implementationDigest": BundleManifestCodec.digestField(object, "implementationDigest", path)};
	}
	static readArtifact(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["artifactId", "kind", "displayName", "portability", "sensitivity", "source", "rawEntries", "portableProjections", "compatibility"]);
		return {"artifactId": BundleManifestCodec.identifierField(object, "artifactId", path), "kind": BundleManifestCodec.identifierField(object, "kind", path), "displayName": BundleManifestCodec.nonEmptyField(object, "displayName", path), "portability": BundleManifestCodec.allowedField(object, "portability", path, ["crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"]), "sensitivity": BundleManifestCodec.allowedField(object, "sensitivity", path, ["public", "personal", "sensitive", "secret"]), "source": BundleManifestCodec.readArtifactSource(BundleManifestCodec.required(object, "source", path), "" + path + ".source"), "rawEntries": BundleManifestCodec.arrayField(object, "rawEntries", path, BundleManifestCodec.readRawEntry), "portableProjections": BundleManifestCodec.arrayField(object, "portableProjections", path, BundleManifestCodec.readProjection), "compatibility": BundleManifestCodec.arrayField(object, "compatibility", path, BundleManifestCodec.readCompatibility)};
	}
	static readArtifactSource(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["logicalRootId", "relativePath", "observedModifiedAt", "observedSizeBytes", "observedDigest"]);
		return {"logicalRootId": BundleManifestCodec.identifierField(object, "logicalRootId", path), "relativePath": BundleManifestCodec.relativePathField(object, "relativePath", path, true), "observedModifiedAt": BundleManifestCodec.nullableTimestampField(object, "observedModifiedAt", path), "observedSizeBytes": BundleManifestCodec.nullableDecimalField(object, "observedSizeBytes", path), "observedDigest": BundleManifestCodec.nullableDigestField(object, "observedDigest", path)};
	}
	static readRawEntry(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["archivePath", "sourceRelativePath", "sizeBytes", "sha256", "modifiedAt"]);
		return {"archivePath": BundleManifestCodec.relativePathField(object, "archivePath", path, false), "sourceRelativePath": BundleManifestCodec.relativePathField(object, "sourceRelativePath", path, false), "sizeBytes": BundleManifestCodec.decimalField(object, "sizeBytes", path), "sha256": BundleManifestCodec.digestField(object, "sha256", path), "modifiedAt": BundleManifestCodec.nullableTimestampField(object, "modifiedAt", path)};
	}
	static readProjectionEntry(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["archivePath", "sizeBytes", "sha256"]);
		return {"archivePath": BundleManifestCodec.relativePathField(object, "archivePath", path, false), "sizeBytes": BundleManifestCodec.decimalField(object, "sizeBytes", path), "sha256": BundleManifestCodec.digestField(object, "sha256", path)};
	}
	static readLimitation(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["code", "message"]);
		return {"code": BundleManifestCodec.identifierField(object, "code", path), "message": BundleManifestCodec.nonEmptyField(object, "message", path)};
	}
	static readProjection(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["projectionId", "sourceArtifactId", "kind", "transformVersion", "transformDigest", "validation", "entries", "limitations"]);
		return {"projectionId": BundleManifestCodec.identifierField(object, "projectionId", path), "sourceArtifactId": BundleManifestCodec.identifierField(object, "sourceArtifactId", path), "kind": BundleManifestCodec.identifierField(object, "kind", path), "transformVersion": BundleManifestCodec.semanticVersionField(object, "transformVersion", path), "transformDigest": BundleManifestCodec.digestField(object, "transformDigest", path), "validation": BundleManifestCodec.projectionValidationField(object, "validation", path), "entries": BundleManifestCodec.arrayField(object, "entries", path, BundleManifestCodec.readProjectionEntry), "limitations": BundleManifestCodec.arrayField(object, "limitations", path, BundleManifestCodec.readLimitation)};
	}
	static readCompatibilityTarget(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["platform", "gameId", "edition", "gameVersion", "channel"]);
		return {"platform": BundleManifestCodec.platformField(object, "platform", path), "gameId": BundleManifestCodec.identifierField(object, "gameId", path), "edition": BundleManifestCodec.identifierField(object, "edition", path), "gameVersion": BundleManifestCodec.nullableStringField(object, "gameVersion", path), "channel": BundleManifestCodec.nullableIdentifierField(object, "channel", path)};
	}
	static readCompatibility(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["compatibilityId", "target", "status", "mechanism", "representation", "projectionId", "reason"]);
		return {"compatibilityId": BundleManifestCodec.identifierField(object, "compatibilityId", path), "target": BundleManifestCodec.readCompatibilityTarget(BundleManifestCodec.required(object, "target", path), "" + path + ".target"), "status": BundleManifestCodec.compatibilityStatusField(object, "status", path), "mechanism": BundleManifestCodec.allowedField(object, "mechanism", path, ["directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"]), "representation": BundleManifestCodec.representationField(object, "representation", path), "projectionId": BundleManifestCodec.nullableIdentifierField(object, "projectionId", path), "reason": BundleManifestCodec.nullableStringField(object, "reason", path)};
	}
	static readExclusion(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["exclusionId", "artifactId", "relativePath", "reason", "message"]);
		return {"exclusionId": BundleManifestCodec.identifierField(object, "exclusionId", path), "artifactId": BundleManifestCodec.nullableIdentifierField(object, "artifactId", path), "relativePath": BundleManifestCodec.nullableRelativePathField(object, "relativePath", path), "reason": BundleManifestCodec.exclusionReasonField(object, "reason", path), "message": BundleManifestCodec.nonEmptyField(object, "message", path)};
	}
	static readWarning(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["code", "artifactId", "message"]);
		return {"code": BundleManifestCodec.identifierField(object, "code", path), "artifactId": BundleManifestCodec.nullableIdentifierField(object, "artifactId", path), "message": BundleManifestCodec.nonEmptyField(object, "message", path)};
	}
	static readCreationReference(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["receiptId", "archivePath", "digest"]);
		const result = {"receiptId": BundleManifestCodec.identifierField(object, "receiptId", path), "archivePath": BundleManifestCodec.relativePathField(object, "archivePath", path, false), "digest": BundleManifestCodec.digestField(object, "digest", path)};
		if (result.archivePath != "gamecarry/receipts/backup.json") {
			BundleManifestCodec.reject("bundle.receipt.path", "" + path + ".archivePath", "Expected \"" + "gamecarry/receipts/backup.json" + "\".");
		};
		return result;
	}
	static readIntegrity(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["algorithm", "payloadEntryCount", "totalPayloadBytes"]);
		return {"algorithm": BundleManifestCodec.digestAlgorithmField(object, "algorithm", path), "payloadEntryCount": BundleManifestCodec.decimalField(object, "payloadEntryCount", path), "totalPayloadBytes": BundleManifestCodec.decimalField(object, "totalPayloadBytes", path)};
	}
	static readCreationReceipt(value, path) {
		const object = BundleManifestCodec.versionedObject(value, path, "gamecarry.bundle-creation-receipt", "1", ["formatVersion", "receiptId", "operationId", "bundleId", "planDigest", "startedAt", "finishedAt", "outcome", "emittedEntryCount", "emittedPayloadBytes", "warnings"]);
		const receipt = {"formatVersion": "gamecarry.bundle-creation-receipt@1", "receiptId": BundleManifestCodec.identifierField(object, "receiptId", path), "operationId": BundleManifestCodec.identifierField(object, "operationId", path), "bundleId": BundleManifestCodec.identifierField(object, "bundleId", path), "planDigest": BundleManifestCodec.digestField(object, "planDigest", path), "startedAt": BundleManifestCodec.timestampField(object, "startedAt", path), "finishedAt": BundleManifestCodec.timestampField(object, "finishedAt", path), "outcome": BundleManifestCodec.creationOutcomeField(object, "outcome", path), "emittedEntryCount": BundleManifestCodec.decimalField(object, "emittedEntryCount", path), "emittedPayloadBytes": BundleManifestCodec.decimalField(object, "emittedPayloadBytes", path), "warnings": BundleManifestCodec.arrayField(object, "warnings", path, BundleManifestCodec.readWarning)};
		if (BundleManifestCodec.compareTimestamp(receipt.finishedAt, receipt.startedAt) < 0) {
			BundleManifestCodec.reject("bundle.creation.time-order", "" + path + ".finishedAt", "The finish time must not be before the start time.");
		};
		return BundleManifestCodec.normalizeCreationReceipt(receipt);
	}
	static readVerificationReceipt(value, path) {
		const object = BundleManifestCodec.versionedObject(value, path, "gamecarry.bundle-verification-receipt", "1", ["formatVersion", "receiptId", "bundleId", "bundleDigest", "manifestDigest", "verifiedAt", "outcome", "observedEntryCount", "observedPayloadBytes", "issues"]);
		const receipt = {"formatVersion": "gamecarry.bundle-verification-receipt@1", "receiptId": BundleManifestCodec.identifierField(object, "receiptId", path), "bundleId": BundleManifestCodec.identifierField(object, "bundleId", path), "bundleDigest": BundleManifestCodec.digestField(object, "bundleDigest", path), "manifestDigest": BundleManifestCodec.digestField(object, "manifestDigest", path), "verifiedAt": BundleManifestCodec.timestampField(object, "verifiedAt", path), "outcome": BundleManifestCodec.verificationOutcomeField(object, "outcome", path), "observedEntryCount": BundleManifestCodec.decimalField(object, "observedEntryCount", path), "observedPayloadBytes": BundleManifestCodec.decimalField(object, "observedPayloadBytes", path), "issues": BundleManifestCodec.arrayField(object, "issues", path, BundleManifestCodec.readWarning)};
		if (receipt.outcome == "invalid" && receipt.issues.length == 0) {
			BundleManifestCodec.reject("bundle.verification.issues", "" + path + ".issues", "An invalid result must explain at least one issue.");
		};
		return BundleManifestCodec.normalizeVerificationReceipt(receipt);
	}
	static readPublicationReceipt(value, path) {
		const object = BundleManifestCodec.versionedObject(value, path, "gamecarry.bundle-publication-receipt", "1", ["formatVersion", "receiptId", "bundleId", "bundleDigest", "manifestDigest", "verificationReceiptId", "verificationReceiptDigest", "destination", "finishedAt", "outcome", "issues"]);
		const receipt = {"formatVersion": "gamecarry.bundle-publication-receipt@1", "receiptId": BundleManifestCodec.identifierField(object, "receiptId", path), "bundleId": BundleManifestCodec.identifierField(object, "bundleId", path), "bundleDigest": BundleManifestCodec.digestField(object, "bundleDigest", path), "manifestDigest": BundleManifestCodec.digestField(object, "manifestDigest", path), "verificationReceiptId": BundleManifestCodec.identifierField(object, "verificationReceiptId", path), "verificationReceiptDigest": BundleManifestCodec.digestField(object, "verificationReceiptDigest", path), "destination": BundleManifestCodec.readDestination(BundleManifestCodec.required(object, "destination", path), "" + path + ".destination"), "finishedAt": BundleManifestCodec.timestampField(object, "finishedAt", path), "outcome": BundleManifestCodec.publicationOutcomeField(object, "outcome", path), "issues": BundleManifestCodec.arrayField(object, "issues", path, BundleManifestCodec.readWarning)};
		if (receipt.outcome != "published" && receipt.issues.length == 0) {
			BundleManifestCodec.reject("bundle.publication.issues", "" + path + ".issues", "A failed or uncertain result must explain at least one issue.");
		};
		return BundleManifestCodec.normalizePublicationReceipt(receipt);
	}
	static readDestination(value, path) {
		const object = BundleManifestCodec.closedObject(value, path, ["providerId", "objectId"]);
		return {"providerId": BundleManifestCodec.identifierField(object, "providerId", path), "objectId": BundleManifestCodec.nonEmptyField(object, "objectId", path)};
	}

	/**
	 * Binds every receipt to the exact canonical evidence that precedes it.
	 */
	static validateLifecycleLinks(manifest, creation, verification, publication) {
		if (creation.bundleId != manifest.bundleId) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-bundle", "$.creationReceipt.bundleId", "The creation receipt must name the manifest bundle.");
		};
		if (creation.planDigest != manifest.provenance.planDigest) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-plan", "$.creationReceipt.planDigest", "The creation receipt must name the manifest plan digest.");
		};
		if (creation.receiptId != manifest.creationReceipt.receiptId) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-id", "$.manifest.creationReceipt.receiptId", "The manifest must name the supplied creation receipt.");
		};
		if (BundleManifestCodec.creationReceiptDigest(creation) != manifest.creationReceipt.digest) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-digest", "$.manifest.creationReceipt.digest", "The manifest creation-receipt digest does not match the canonical receipt bytes.");
		};
		if (creation.emittedEntryCount != manifest.integrity.payloadEntryCount) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-entry-count", "$.creationReceipt.emittedEntryCount", "The creation receipt payload count must match the manifest.");
		};
		if (creation.emittedPayloadBytes != manifest.integrity.totalPayloadBytes) {
			BundleManifestCodec.reject("bundle.lifecycle.creation-payload-bytes", "$.creationReceipt.emittedPayloadBytes", "The creation receipt payload bytes must match the manifest.");
		};
		if (verification == null) {
			if (publication != null) {
				BundleManifestCodec.reject("bundle.lifecycle.publication-verification", "$.publicationReceipt", "Publication evidence requires the verification receipt that it cites.");
			};
		} else {
			const receipt = verification;
			if (receipt.bundleId != manifest.bundleId) {
				BundleManifestCodec.reject("bundle.lifecycle.verification-bundle", "$.verificationReceipt.bundleId", "The verification receipt must name the manifest bundle.");
			};
			if (BundleManifestCodec.compareTimestamp(receipt.verifiedAt, creation.finishedAt) < 0) {
				BundleManifestCodec.reject("bundle.lifecycle.verification-time-order", "$.verificationReceipt.verifiedAt", "Bundle verification cannot finish before bundle creation.");
			};
			switch (receipt.outcome) {
				case "invalid":
					break
				case "verified":
					if (receipt.manifestDigest != BundleManifestCodec.manifestDigest(manifest)) {
						BundleManifestCodec.reject("bundle.lifecycle.manifest-digest", "$.verificationReceipt.manifestDigest", "The verified manifest digest does not match the canonical manifest bytes.");
					};
					if (receipt.observedEntryCount != manifest.integrity.payloadEntryCount) {
						BundleManifestCodec.reject("bundle.lifecycle.verification-entry-count", "$.verificationReceipt.observedEntryCount", "The verified payload count must match the manifest.");
					};
					if (receipt.observedPayloadBytes != manifest.integrity.totalPayloadBytes) {
						BundleManifestCodec.reject("bundle.lifecycle.verification-payload-bytes", "$.verificationReceipt.observedPayloadBytes", "The verified payload bytes must match the manifest.");
					};
					break
			};
			if (publication != null) {
				const published = publication;
				if (receipt.outcome != "verified") {
					BundleManifestCodec.reject("bundle.lifecycle.publication-verification", "$.verificationReceipt.outcome", "Publication evidence requires a verified bundle.");
				};
				if (published.bundleId != manifest.bundleId) {
					BundleManifestCodec.reject("bundle.lifecycle.publication-bundle", "$.publicationReceipt.bundleId", "The publication receipt must name the manifest bundle.");
				};
				if (published.bundleDigest != receipt.bundleDigest) {
					BundleManifestCodec.reject("bundle.lifecycle.publication-bundle-digest", "$.publicationReceipt.bundleDigest", "The publication receipt must name the verified bundle digest.");
				};
				if (published.manifestDigest != receipt.manifestDigest) {
					BundleManifestCodec.reject("bundle.lifecycle.publication-manifest-digest", "$.publicationReceipt.manifestDigest", "The publication receipt must name the verified manifest digest.");
				};
				if (published.verificationReceiptId != receipt.receiptId) {
					BundleManifestCodec.reject("bundle.lifecycle.verification-id", "$.publicationReceipt.verificationReceiptId", "The publication receipt must name the supplied verification receipt.");
				};
				if (published.verificationReceiptDigest != BundleManifestCodec.verificationReceiptDigest(receipt)) {
					BundleManifestCodec.reject("bundle.lifecycle.verification-digest", "$.publicationReceipt.verificationReceiptDigest", "The publication receipt verification digest does not match the canonical receipt bytes.");
				};
				if (BundleManifestCodec.compareTimestamp(published.finishedAt, receipt.verifiedAt) < 0) {
					BundleManifestCodec.reject("bundle.lifecycle.publication-time-order", "$.publicationReceipt.finishedAt", "Publication cannot finish before bundle verification.");
				};
			};
		};
	}
	static validateManifest(manifest, path) {
		const artifactIds = new StringMap();
		const projectionIds = new StringMap();
		const archivePaths = new StringMap();
		const lowercaseAliasPaths = new StringMap();
		let entryCount = 0;
		let totalBytes = "0";
		BundleManifestCodec.reserveArchivePath("gamecarry/receipts/backup.json", "" + path + ".creationReceipt.archivePath", archivePaths, lowercaseAliasPaths);
		BundleManifestCodec.reserveArchivePath("gamecarry/manifest.json", "" + path + ".formatVersion", archivePaths, lowercaseAliasPaths);
		BundleManifestCodec.reserveArchivePath("gamecarry/manifest.sha256", "" + path + ".formatVersion", archivePaths, lowercaseAliasPaths);
		let _g = 0;
		const _g1 = manifest.artifacts.length;
		while (_g < _g1) {
			const artifactIndex = _g++;
			const artifact = manifest.artifacts[artifactIndex];
			const artifactPath = "" + path + ".artifacts[" + artifactIndex + "]";
			if (artifactIds.exists(artifact.artifactId)) {
				BundleManifestCodec.reject("bundle.artifact.duplicate", "" + artifactPath + ".artifactId", "Duplicate artifact ID \"" + artifact.artifactId + "\".");
			};
			artifactIds.set(artifact.artifactId, true);
			let _g1 = 0;
			const _g2 = artifact.rawEntries.length;
			while (_g1 < _g2) {
				const entryIndex = _g1++;
				const entry = artifact.rawEntries[entryIndex];
				const entryPath = "" + artifactPath + ".rawEntries[" + entryIndex + "]";
				BundleManifestCodec.requireArchivePrefix(entry.archivePath, "raw/" + artifact.artifactId + "/", "" + entryPath + ".archivePath");
				BundleManifestCodec.reserveArchivePath(entry.archivePath, "" + entryPath + ".archivePath", archivePaths, lowercaseAliasPaths);
				++entryCount;
				totalBytes = BundleManifestCodec.addDecimal(totalBytes, entry.sizeBytes);
			};
			const localProjectionIds = new StringMap();
			const passedProjectionIds = new StringMap();
			let hasPassedProjection = false;
			let _g3 = 0;
			const _g4 = artifact.portableProjections.length;
			while (_g3 < _g4) {
				const projectionIndex = _g3++;
				const projection = artifact.portableProjections[projectionIndex];
				const projectionPath = "" + artifactPath + ".portableProjections[" + projectionIndex + "]";
				if (projection.sourceArtifactId != artifact.artifactId) {
					BundleManifestCodec.reject("bundle.projection.source", "" + projectionPath + ".sourceArtifactId", "The projection must name its containing artifact.");
				};
				if (projectionIds.exists(projection.projectionId)) {
					BundleManifestCodec.reject("bundle.projection.duplicate", "" + projectionPath + ".projectionId", "Duplicate projection ID \"" + projection.projectionId + "\".");
				};
				projectionIds.set(projection.projectionId, true);
				localProjectionIds.set(projection.projectionId, true);
				switch (projection.validation) {
					case "failed":
						if (projection.limitations.length == 0) {
							BundleManifestCodec.reject("bundle.projection.limitations", "" + projectionPath + ".limitations", "A failed projection must explain at least one limitation.");
						};
						if (projection.entries.length != 0) {
							BundleManifestCodec.reject("bundle.projection.failed-entries", "" + projectionPath + ".entries", "A failed projection cannot publish derived payload entries.");
						};
						break
					case "passed":
						if (projection.entries.length == 0) {
							BundleManifestCodec.reject("bundle.projection.entries", "" + projectionPath + ".entries", "A passed projection must contain at least one payload entry.");
						};
						passedProjectionIds.set(projection.projectionId, true);
						hasPassedProjection = true;
						break
				};
				let _g = 0;
				const _g1 = projection.entries.length;
				while (_g < _g1) {
					const entryIndex = _g++;
					const entry = projection.entries[entryIndex];
					const entryPath = "" + projectionPath + ".entries[" + entryIndex + "]";
					BundleManifestCodec.requireArchivePrefix(entry.archivePath, "portable/" + artifact.artifactId + "/", "" + entryPath + ".archivePath");
					BundleManifestCodec.reserveArchivePath(entry.archivePath, "" + entryPath + ".archivePath", archivePaths, lowercaseAliasPaths);
					++entryCount;
					totalBytes = BundleManifestCodec.addDecimal(totalBytes, entry.sizeBytes);
				};
			};
			if (artifact.rawEntries.length == 0 && !hasPassedProjection) {
				BundleManifestCodec.reject("bundle.artifact.payload", artifactPath, "An artifact must contain raw payload entries or one passed portable projection.");
			};
			const compatibilityIds = new StringMap();
			let _g5 = 0;
			const _g6 = artifact.compatibility.length;
			while (_g5 < _g6) {
				const compatibilityIndex = _g5++;
				const compatibility = artifact.compatibility[compatibilityIndex];
				const compatibilityPath = "" + artifactPath + ".compatibility[" + compatibilityIndex + "]";
				if (compatibilityIds.exists(compatibility.compatibilityId)) {
					BundleManifestCodec.reject("bundle.compatibility.duplicate", "" + compatibilityPath + ".compatibilityId", "Duplicate compatibility ID \"" + compatibility.compatibilityId + "\".");
				};
				compatibilityIds.set(compatibility.compatibilityId, true);
				BundleManifestCodec.validateCompatibility(compatibility, localProjectionIds, passedProjectionIds, artifact.rawEntries.length > 0, compatibilityPath);
			};
		};
		const exclusionIds = new StringMap();
		let _g2 = 0;
		const _g3 = manifest.exclusions.length;
		while (_g2 < _g3) {
			const index = _g2++;
			const exclusion = manifest.exclusions[index];
			const exclusionPath = "" + path + ".exclusions[" + index + "]";
			if (exclusionIds.exists(exclusion.exclusionId)) {
				BundleManifestCodec.reject("bundle.exclusion.duplicate", "" + exclusionPath + ".exclusionId", "Duplicate exclusion ID \"" + exclusion.exclusionId + "\".");
			};
			exclusionIds.set(exclusion.exclusionId, true);
			if (exclusion.artifactId == null && exclusion.relativePath == null) {
				BundleManifestCodec.reject("bundle.exclusion.scope", exclusionPath, "An exclusion must name an artifact or relative path.");
			};
			const _g = exclusion.artifactId;
			if (_g != null) {
				const artifactId = _g;
				if (!artifactIds.exists(artifactId)) {
					BundleManifestCodec.reject("bundle.artifact.reference", "" + exclusionPath + ".artifactId", "Unknown artifact ID \"" + artifactId + "\".");
				};
			};
		};
		let _g4 = 0;
		const _g5 = manifest.warnings.length;
		while (_g4 < _g5) {
			const index = _g4++;
			const warning = manifest.warnings[index];
			const _g = warning.artifactId;
			if (_g != null) {
				const artifactId = _g;
				if (!artifactIds.exists(artifactId)) {
					BundleManifestCodec.reject("bundle.artifact.reference", "" + path + ".warnings[" + index + "].artifactId", "Unknown artifact ID \"" + artifactId + "\".");
				};
			};
		};
		if (manifest.integrity.payloadEntryCount != ((entryCount == null) ? "null" : "" + entryCount)) {
			BundleManifestCodec.reject("bundle.integrity.entry-count", "" + path + ".integrity.payloadEntryCount", "Expected " + ((entryCount == null) ? "null" : "" + entryCount) + " declared payload entries.");
		};
		if (manifest.integrity.totalPayloadBytes != totalBytes) {
			BundleManifestCodec.reject("bundle.integrity.total-bytes", "" + path + ".integrity.totalPayloadBytes", "Expected " + totalBytes + " declared payload bytes.");
		};
	}
	static validateCompatibility(value, projections, passedProjections, rawAvailable, path) {
		switch (value.representation) {
			case "none":
				if (value.projectionId != null) {
					BundleManifestCodec.reject("bundle.compatibility.projection", "" + path + ".projectionId", "A missing representation cannot name a projection.");
				};
				break
			case "projection":
				const _g = value.projectionId;
				if (_g == null) {
					BundleManifestCodec.reject("bundle.compatibility.projection", "" + path + ".projectionId", "A projection representation must name a local projection.");
				} else {
					const projectionId = _g;
					if (!projections.exists(projectionId)) {
						BundleManifestCodec.reject("bundle.compatibility.projection", "" + path + ".projectionId", "A projection representation must name a local projection.");
					};
					if (!passedProjections.exists(projectionId)) {
						BundleManifestCodec.reject("bundle.compatibility.projection-validation", "" + path + ".projectionId", "A compatibility choice cannot select a failed projection.");
					};
				};
				break
			case "raw":
				if (value.projectionId != null) {
					BundleManifestCodec.reject("bundle.compatibility.projection", "" + path + ".projectionId", "A raw representation cannot name a projection.");
				};
				if (!rawAvailable) {
					BundleManifestCodec.reject("bundle.compatibility.raw", path, "A raw representation requires at least one raw payload entry.");
				};
				break
		};
		switch (value.status) {
			case "compatible":
				if (value.representation == "none" || value.mechanism == "unsupported") {
					BundleManifestCodec.reject("bundle.compatibility.choice", path, "A compatible target must name a supported representation and mechanism.");
				};
				break
			case "incompatible":case "unknown":
				if (value.representation != "none" || value.mechanism != "unsupported") {
					BundleManifestCodec.reject("bundle.compatibility.choice", path, "An incompatible or unknown target cannot select restore bytes.");
				};
				if (value.reason == null) {
					BundleManifestCodec.reject("bundle.compatibility.reason", "" + path + ".reason", "An incompatible or unknown target must explain why.");
				};
				break
		};
	}
	static requireArchivePrefix(value, prefix, path) {
		if (!value.startsWith(prefix) || value.length == prefix.length) {
			BundleManifestCodec.reject("bundle.path.role", path, "Expected an archive path below \"" + prefix + "\".");
		};
	}
	static reserveArchivePath(value, path, exact, lowercaseAliases) {
		if (exact.exists(value)) {
			BundleManifestCodec.reject("bundle.path.duplicate", path, "Archive path \"" + value + "\" is already declared at " + exact.get(value) + ".");
		};
		exact.set(value, path);
		const lowercaseKey = String.prototype.normalize.call(value, "NFC").toLowerCase();
		if (lowercaseAliases.exists(lowercaseKey)) {
			BundleManifestCodec.reject("bundle.path.lowercase-alias", path, "Archive path \"" + value + "\" has the same NFC-plus-lowercase alias as " + lowercaseAliases.get(lowercaseKey) + ".");
		};
		lowercaseAliases.set(lowercaseKey, path);
	}
	static normalizeManifest(value) {
		const _this = value.artifacts;
		const f = BundleManifestCodec.normalizeArtifact;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const artifacts = result;
		artifacts.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.artifactId, right.artifactId);
		});
		const exclusions = value.exclusions.slice();
		exclusions.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.exclusionId, right.exclusionId);
		});
		return {"formatVersion": "gamecarry.bundle-manifest@2", "bundleId": value.bundleId, "createdAt": value.createdAt, "engineVersion": value.engineVersion, "source": value.source, "plugin": value.plugin, "backupMode": value.backupMode, "artifacts": artifacts, "exclusions": exclusions, "warnings": BundleManifestCodec.normalizeWarnings(value.warnings), "provenance": value.provenance, "creationReceipt": value.creationReceipt, "integrity": value.integrity};
	}
	static normalizeArtifact(value) {
		const rawEntries = value.rawEntries.slice();
		rawEntries.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.archivePath, right.archivePath);
		});
		const _this = value.portableProjections;
		const f = BundleManifestCodec.normalizeProjection;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const projections = result;
		projections.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.projectionId, right.projectionId);
		});
		const compatibility = value.compatibility.slice();
		compatibility.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.compatibilityId, right.compatibilityId);
		});
		return {"artifactId": value.artifactId, "kind": value.kind, "displayName": value.displayName, "portability": value.portability, "sensitivity": value.sensitivity, "source": value.source, "rawEntries": rawEntries, "portableProjections": projections, "compatibility": compatibility};
	}
	static normalizeProjection(value) {
		const entries = value.entries.slice();
		entries.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.archivePath, right.archivePath);
		});
		const limitations = value.limitations.slice();
		limitations.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings("" + left.code + "\x00" + left.message, "" + right.code + "\x00" + right.message);
		});
		return {"projectionId": value.projectionId, "sourceArtifactId": value.sourceArtifactId, "kind": value.kind, "transformVersion": value.transformVersion, "transformDigest": value.transformDigest, "validation": value.validation, "entries": entries, "limitations": limitations};
	}
	static normalizeWarnings(values) {
		const result = values.slice();
		result.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings("" + left.code + "\x00" + ((left.artifactId == null) ? "" : left.artifactId) + "\x00" + left.message, "" + right.code + "\x00" + ((right.artifactId == null) ? "" : right.artifactId) + "\x00" + right.message);
		});
		return result;
	}
	static normalizeCreationReceipt(value) {
		return {"formatVersion": "gamecarry.bundle-creation-receipt@1", "receiptId": value.receiptId, "operationId": value.operationId, "bundleId": value.bundleId, "planDigest": value.planDigest, "startedAt": value.startedAt, "finishedAt": value.finishedAt, "outcome": value.outcome, "emittedEntryCount": value.emittedEntryCount, "emittedPayloadBytes": value.emittedPayloadBytes, "warnings": BundleManifestCodec.normalizeWarnings(value.warnings)};
	}
	static normalizeVerificationReceipt(value) {
		return {"formatVersion": "gamecarry.bundle-verification-receipt@1", "receiptId": value.receiptId, "bundleId": value.bundleId, "bundleDigest": value.bundleDigest, "manifestDigest": value.manifestDigest, "verifiedAt": value.verifiedAt, "outcome": value.outcome, "observedEntryCount": value.observedEntryCount, "observedPayloadBytes": value.observedPayloadBytes, "issues": BundleManifestCodec.normalizeWarnings(value.issues)};
	}
	static normalizePublicationReceipt(value) {
		return {"formatVersion": "gamecarry.bundle-publication-receipt@1", "receiptId": value.receiptId, "bundleId": value.bundleId, "bundleDigest": value.bundleDigest, "manifestDigest": value.manifestDigest, "verificationReceiptId": value.verificationReceiptId, "verificationReceiptDigest": value.verificationReceiptDigest, "destination": value.destination, "finishedAt": value.finishedAt, "outcome": value.outcome, "issues": BundleManifestCodec.normalizeWarnings(value.issues)};
	}
	static manifestWire(value) {
		const value1 = value.bundleId;
		const value2 = value.createdAt;
		const value3 = value.engineVersion;
		const tmp = BundleManifestCodec.sourceWire(value.source);
		const tmp1 = BundleManifestCodec.pluginWire(value.plugin);
		const tmp2 = BundleManifestCodec.backupModeText(value.backupMode);
		const _this = value.artifacts;
		const f = BundleManifestCodec.artifactWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const tmp3 = result;
		const _this1 = value.exclusions;
		const f1 = BundleManifestCodec.exclusionWire;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f1(_this1[i]);
		};
		const tmp4 = result1;
		const _this2 = value.warnings;
		const f2 = BundleManifestCodec.warningWire;
		const result2 = new Array(_this2.length);
		let _g4 = 0;
		const _g5 = _this2.length;
		while (_g4 < _g5) {
			const i = _g4++;
			result2[i] = f2(_this2[i]);
		};
		return {"formatVersion": "gamecarry.bundle-manifest@2", "bundleId": value1, "createdAt": value2, "engineVersion": value3, "source": tmp, "plugin": tmp1, "backupMode": tmp2, "artifacts": tmp3, "exclusions": tmp4, "warnings": result2, "provenance": BundleManifestCodec.provenanceWire(value.provenance), "creationReceipt": BundleManifestCodec.creationReferenceWire(value.creationReceipt), "integrity": BundleManifestCodec.integrityWire(value.integrity)};
	}
	static sourceWire(value) {
		return {"installationId": value.installationId, "gameId": value.gameId, "edition": value.edition, "gameVersion": value.gameVersion, "channel": value.channel, "platform": BundleManifestCodec.platformText(value.platform)};
	}
	static pluginWire(value) {
		return {"id": value.id, "version": value.version, "digest": value.digest};
	}
	static provenanceWire(value) {
		return {"planDigest": value.planDigest, "sourceObservationDigest": value.sourceObservationDigest, "implementationDigest": value.implementationDigest};
	}
	static artifactWire(value) {
		const value1 = value.artifactId;
		const value2 = value.kind;
		const value3 = value.displayName;
		const tmp = BundleManifestCodec.portabilityText(value.portability);
		const tmp1 = BundleManifestCodec.sensitivityText(value.sensitivity);
		const tmp2 = BundleManifestCodec.artifactSourceWire(value.source);
		const _this = value.rawEntries;
		const f = BundleManifestCodec.rawEntryWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const tmp3 = result;
		const _this1 = value.portableProjections;
		const f1 = BundleManifestCodec.projectionWire;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f1(_this1[i]);
		};
		const tmp4 = result1;
		const _this2 = value.compatibility;
		const f2 = BundleManifestCodec.compatibilityWire;
		const result2 = new Array(_this2.length);
		let _g4 = 0;
		const _g5 = _this2.length;
		while (_g4 < _g5) {
			const i = _g4++;
			result2[i] = f2(_this2[i]);
		};
		return {"artifactId": value1, "kind": value2, "displayName": value3, "portability": tmp, "sensitivity": tmp1, "source": tmp2, "rawEntries": tmp3, "portableProjections": tmp4, "compatibility": result2};
	}
	static artifactSourceWire(value) {
		return {"logicalRootId": value.logicalRootId, "relativePath": value.relativePath, "observedModifiedAt": value.observedModifiedAt, "observedSizeBytes": value.observedSizeBytes, "observedDigest": value.observedDigest};
	}
	static rawEntryWire(value) {
		return {"archivePath": value.archivePath, "sourceRelativePath": value.sourceRelativePath, "sizeBytes": value.sizeBytes, "sha256": value.sha256, "modifiedAt": value.modifiedAt};
	}
	static projectionWire(value) {
		const value1 = value.projectionId;
		const value2 = value.sourceArtifactId;
		const value3 = value.kind;
		const value4 = value.transformVersion;
		const value5 = value.transformDigest;
		const tmp = BundleManifestCodec.projectionValidationText(value.validation);
		const _this = value.entries;
		const f = BundleManifestCodec.projectionEntryWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const tmp1 = result;
		const _this1 = value.limitations;
		const f1 = BundleManifestCodec.limitationWire;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f1(_this1[i]);
		};
		return {"projectionId": value1, "sourceArtifactId": value2, "kind": value3, "transformVersion": value4, "transformDigest": value5, "validation": tmp, "entries": tmp1, "limitations": result1};
	}
	static projectionEntryWire(value) {
		return {"archivePath": value.archivePath, "sizeBytes": value.sizeBytes, "sha256": value.sha256};
	}
	static limitationWire(value) {
		return {"code": value.code, "message": value.message};
	}
	static compatibilityWire(value) {
		return {"compatibilityId": value.compatibilityId, "target": BundleManifestCodec.compatibilityTargetWire(value.target), "status": BundleManifestCodec.compatibilityStatusText(value.status), "mechanism": BundleManifestCodec.restoreMechanismText(value.mechanism), "representation": BundleManifestCodec.representationText(value.representation), "projectionId": value.projectionId, "reason": value.reason};
	}
	static compatibilityTargetWire(value) {
		return {"platform": BundleManifestCodec.platformText(value.platform), "gameId": value.gameId, "edition": value.edition, "gameVersion": value.gameVersion, "channel": value.channel};
	}
	static exclusionWire(value) {
		return {"exclusionId": value.exclusionId, "artifactId": value.artifactId, "relativePath": value.relativePath, "reason": BundleManifestCodec.exclusionReasonText(value.reason), "message": value.message};
	}
	static warningWire(value) {
		return {"code": value.code, "artifactId": value.artifactId, "message": value.message};
	}
	static creationReferenceWire(value) {
		return {"receiptId": value.receiptId, "archivePath": value.archivePath, "digest": value.digest};
	}
	static integrityWire(value) {
		return {"algorithm": BundleManifestCodec.digestAlgorithmText(value.algorithm), "payloadEntryCount": value.payloadEntryCount, "totalPayloadBytes": value.totalPayloadBytes};
	}
	static creationReceiptWire(value) {
		const value1 = value.receiptId;
		const value2 = value.operationId;
		const value3 = value.bundleId;
		const value4 = value.planDigest;
		const value5 = value.startedAt;
		const value6 = value.finishedAt;
		const tmp = BundleManifestCodec.creationOutcomeText(value.outcome);
		const value7 = value.emittedEntryCount;
		const value8 = value.emittedPayloadBytes;
		const _this = value.warnings;
		const f = BundleManifestCodec.warningWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		return {"formatVersion": "gamecarry.bundle-creation-receipt@1", "receiptId": value1, "operationId": value2, "bundleId": value3, "planDigest": value4, "startedAt": value5, "finishedAt": value6, "outcome": tmp, "emittedEntryCount": value7, "emittedPayloadBytes": value8, "warnings": result};
	}
	static verificationReceiptWire(value) {
		const value1 = value.receiptId;
		const value2 = value.bundleId;
		const value3 = value.bundleDigest;
		const value4 = value.manifestDigest;
		const value5 = value.verifiedAt;
		const tmp = BundleManifestCodec.verificationOutcomeText(value.outcome);
		const value6 = value.observedEntryCount;
		const value7 = value.observedPayloadBytes;
		const _this = value.issues;
		const f = BundleManifestCodec.warningWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		return {"formatVersion": "gamecarry.bundle-verification-receipt@1", "receiptId": value1, "bundleId": value2, "bundleDigest": value3, "manifestDigest": value4, "verifiedAt": value5, "outcome": tmp, "observedEntryCount": value6, "observedPayloadBytes": value7, "issues": result};
	}
	static publicationReceiptWire(value) {
		const value1 = value.receiptId;
		const value2 = value.bundleId;
		const value3 = value.bundleDigest;
		const value4 = value.manifestDigest;
		const value5 = value.verificationReceiptId;
		const value6 = value.verificationReceiptDigest;
		const tmp = BundleManifestCodec.destinationWire(value.destination);
		const value7 = value.finishedAt;
		const tmp1 = BundleManifestCodec.publicationOutcomeText(value.outcome);
		const _this = value.issues;
		const f = BundleManifestCodec.warningWire;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		return {"formatVersion": "gamecarry.bundle-publication-receipt@1", "receiptId": value1, "bundleId": value2, "bundleDigest": value3, "manifestDigest": value4, "verificationReceiptId": value5, "verificationReceiptDigest": value6, "destination": tmp, "finishedAt": value7, "outcome": tmp1, "issues": result};
	}
	static destinationWire(value) {
		return {"providerId": value.providerId, "objectId": value.objectId};
	}
	static backupModeText(value) {
		switch (value) {
			case "complete":
				return "complete";
				break
			case "selected":
				return "selected";
				break
		};
	}
	static platformText(value) {
		switch (value) {
			case "android":
				return "android";
				break
			case "ios":
				return "ios";
				break
			case "linux":
				return "linux";
				break
			case "macos":
				return "macos";
				break
			case "windows":
				return "windows";
				break
		};
	}
	static digestAlgorithmText(value) {
		switch (value) {
			case "sha256":
				return "sha256";
				break
		};
	}
	static projectionValidationText(value) {
		switch (value) {
			case "failed":
				return "failed";
				break
			case "passed":
				return "passed";
				break
		};
	}
	static compatibilityStatusText(value) {
		switch (value) {
			case "compatible":
				return "compatible";
				break
			case "incompatible":
				return "incompatible";
				break
			case "unknown":
				return "unknown";
				break
		};
	}
	static representationText(value) {
		switch (value) {
			case "none":
				return "none";
				break
			case "projection":
				return "projection";
				break
			case "raw":
				return "raw";
				break
		};
	}
	static exclusionReasonText(value) {
		switch (value) {
			case "accountManaged":
				return "accountManaged";
				break
			case "policyExcluded":
				return "policyExcluded";
				break
			case "projectionFailed":
				return "projectionFailed";
				break
			case "protected":
				return "protected";
				break
			case "sourceUnavailable":
				return "sourceUnavailable";
				break
			case "unsupported":
				return "unsupported";
				break
			case "userExcluded":
				return "userExcluded";
				break
		};
	}
	static portabilityText(value) {
		return value;
	}
	static sensitivityText(value) {
		return value;
	}
	static restoreMechanismText(value) {
		return value;
	}
	static creationOutcomeText(value) {
		switch (value) {
			case "emitted":
				return "emitted";
				break
		};
	}
	static verificationOutcomeText(value) {
		switch (value) {
			case "invalid":
				return "invalid";
				break
			case "verified":
				return "verified";
				break
		};
	}
	static publicationOutcomeText(value) {
		switch (value) {
			case "failed":
				return "failed";
				break
			case "published":
				return "published";
				break
			case "uncertain":
				return "uncertain";
				break
		};
	}
	static closedObject(value, path, allowed) {
		let object = BundleManifestCodec.expectObject(value, path);
		let _g = 0;
		const _g1 = Object.keys(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				BundleManifestCodec.reject("bundle.field.unknown", "" + path + "." + name, "Unknown bundle field \"" + name + "\".");
			};
		};
		return object;
	}

	/**
	 * Checks a wire version before interpreting the version's field vocabulary.
	 */
	static versionedObject(value, path, schema, major, allowed) {
		let object = BundleManifestCodec.expectObject(value, path);
		BundleManifestCodec.readVersion(object, path, schema, major);
		let _g = 0;
		const _g1 = Object.keys(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				BundleManifestCodec.reject("bundle.field.unknown", "" + path + "." + name, "Unknown bundle field \"" + name + "\".");
			};
		};
		return object;
	}
	static expectObject(value, path) {
		const object = UnknownNarrow.record(value);
		if (object == null) {
			return BundleManifestCodec.reject("field.object", path, "Expected an object.");
		};
		return object;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			BundleManifestCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Object.prototype.hasOwnProperty.call(object, name) ? object[name] : undefined;
	}
	static nonEmptyField(object, name, path) {
		return BundleManifestCodec.nonEmptyString(BundleManifestCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		const result = UnknownNarrow.string(value);
		if (result == null || result.length == 0) {
			return BundleManifestCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return result;
	}
	static identifierField(object, name, path) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		BundleManifestCodec.validateIdentifier(value, "" + path + "." + name);
		return value;
	}
	static validateIdentifier(value, path) {
		if (value == null || value.length == 0 || value.length > 128 || !BundleManifestCodec.IDENTIFIER.match(value)) {
			BundleManifestCodec.reject("field.identifier", path, "Expected a canonical identifier.");
		};
	}
	static nullableIdentifierField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		if (text.length > 128 || !BundleManifestCodec.IDENTIFIER.match(text)) {
			BundleManifestCodec.reject("field.identifier", "" + path + "." + name, "Expected a canonical identifier or null.");
		};
		return text;
	}
	static semanticVersionField(object, name, path) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		if (!BundleManifestCodec.isSemanticVersion(value)) {
			BundleManifestCodec.reject("field.semantic-version", "" + path + "." + name, "Expected a semantic version.");
		};
		return value;
	}

	/**
	 * Implements the closed SemVer 2.0 identifier grammar without numeric coercion.
	 */
	static isSemanticVersion(value) {
		const buildParts = value.split("+");
		if (buildParts.length > 2 || buildParts.length == 2 && !BundleManifestCodec.validSemVerIdentifiers(buildParts[1], false)) {
			return false;
		};
		const releaseAndPre = buildParts[0];
		const dash = releaseAndPre.indexOf("-");
		const core = (dash < 0) ? releaseAndPre : HxOverrides.substr(releaseAndPre, 0, dash);
		const prerelease = (dash < 0) ? null : HxOverrides.substr(releaseAndPre, dash + 1, null);
		const coreParts = core.split(".");
		if (coreParts.length != 3) {
			return false;
		};
		let _g = 0;
		while (_g < coreParts.length) {
			const part = coreParts[_g];
			++_g;
			if (!BundleManifestCodec.canonicalDigits(part)) {
				return false;
			};
		};
		if (prerelease != null) {
			return BundleManifestCodec.validSemVerIdentifiers(prerelease, true);
		} else {
			return true;
		};
	}
	static validSemVerIdentifiers(value, rejectLeadingZeroNumeric) {
		if (value.length == 0) {
			return false;
		};
		let _g = 0;
		const _g1 = value.split(".");
		while (_g < _g1.length) {
			const identifier = _g1[_g];
			++_g;
			if (identifier.length == 0) {
				return false;
			};
			let numeric = true;
			let _g2 = 0;
			const _g3 = identifier.length;
			while (_g2 < _g3) {
				const index = _g2++;
				const unit = BundleManifestCodec.codeUnit(identifier, index, "$.semanticVersion");
				const digit = unit >= 48 && unit <= 57;
				const letter = unit >= 65 && unit <= 90 || unit >= 97 && unit <= 122;
				if (!digit && !letter && unit != 45) {
					return false;
				};
				if (!digit) {
					numeric = false;
				};
			};
			if (rejectLeadingZeroNumeric && numeric && identifier.length > 1 && identifier.charAt(0) == "0") {
				return false;
			};
		};
		return true;
	}
	static allowedField(object, name, path, allowed) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		if (allowed.indexOf(value) < 0) {
			BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported value \"" + value + "\".");
		};
		return value;
	}
	static backupModeField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["complete", "selected"]);
		switch (_g) {
			case "complete":
				return "complete";
				break
			case "selected":
				return "selected";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported backup mode \"" + value + "\".");
		};
	}
	static platformField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["windows", "macos", "linux", "android", "ios"]);
		switch (_g) {
			case "android":
				return "android";
				break
			case "ios":
				return "ios";
				break
			case "linux":
				return "linux";
				break
			case "macos":
				return "macos";
				break
			case "windows":
				return "windows";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported bundle platform \"" + value + "\".");
		};
	}
	static digestAlgorithmField(object, name, path) {
		BundleManifestCodec.exactStringField(object, name, path, "sha256");
		return "sha256";
	}
	static projectionValidationField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["passed", "failed"]);
		switch (_g) {
			case "failed":
				return "failed";
				break
			case "passed":
				return "passed";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported projection validation \"" + value + "\".");
		};
	}
	static compatibilityStatusField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["compatible", "incompatible", "unknown"]);
		switch (_g) {
			case "compatible":
				return "compatible";
				break
			case "incompatible":
				return "incompatible";
				break
			case "unknown":
				return "unknown";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported compatibility status \"" + value + "\".");
		};
	}
	static representationField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["raw", "projection", "none"]);
		switch (_g) {
			case "none":
				return "none";
				break
			case "projection":
				return "projection";
				break
			case "raw":
				return "raw";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported representation \"" + value + "\".");
		};
	}
	static exclusionReasonField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["userExcluded", "policyExcluded", "protected", "accountManaged", "unsupported", "sourceUnavailable", "projectionFailed"]);
		switch (_g) {
			case "accountManaged":
				return "accountManaged";
				break
			case "policyExcluded":
				return "policyExcluded";
				break
			case "projectionFailed":
				return "projectionFailed";
				break
			case "protected":
				return "protected";
				break
			case "sourceUnavailable":
				return "sourceUnavailable";
				break
			case "unsupported":
				return "unsupported";
				break
			case "userExcluded":
				return "userExcluded";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported exclusion reason \"" + value + "\".");
		};
	}
	static creationOutcomeField(object, name, path) {
		BundleManifestCodec.exactStringField(object, name, path, "emitted");
		return "emitted";
	}
	static verificationOutcomeField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["verified", "invalid"]);
		switch (_g) {
			case "invalid":
				return "invalid";
				break
			case "verified":
				return "verified";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported verification outcome \"" + value + "\".");
		};
	}
	static publicationOutcomeField(object, name, path) {
		const _g = BundleManifestCodec.allowedField(object, name, path, ["published", "failed", "uncertain"]);
		switch (_g) {
			case "failed":
				return "failed";
				break
			case "published":
				return "published";
				break
			case "uncertain":
				return "uncertain";
				break
			default:
			const value = _g;
			return BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Unsupported publication outcome \"" + value + "\".");
		};
	}
	static exactStringField(object, name, path, expected) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		if (value != expected) {
			BundleManifestCodec.reject("field.enum", "" + path + "." + name, "Expected \"" + expected + "\".");
		};
		return value;
	}
	static digestField(object, name, path) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		BundleManifestCodec.validateDigest(value, "" + path + "." + name);
		return value;
	}
	static validateDigest(value, path) {
		if (!BundleManifestCodec.DIGEST.match(value)) {
			BundleManifestCodec.reject("field.digest", path, "Expected a lowercase sha256:<64 hex digits> digest.");
		};
	}
	static nullableDigestField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		if (!BundleManifestCodec.DIGEST.match(text)) {
			BundleManifestCodec.reject("field.digest", "" + path + "." + name, "Expected a lowercase sha256:<64 hex digits> digest or null.");
		};
		return text;
	}
	static decimalField(object, name, path) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		BundleManifestCodec.validateDecimal(value, "" + path + "." + name);
		return value;
	}
	static validateDecimal(value, path) {
		if (!BundleManifestCodec.canonicalDigits(value) || BundleManifestCodec.compareDecimal(value, "18446744073709551615") > 0) {
			BundleManifestCodec.reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
		};
	}
	static nullableDecimalField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		if (!BundleManifestCodec.canonicalDigits(text) || BundleManifestCodec.compareDecimal(text, "18446744073709551615") > 0) {
			BundleManifestCodec.reject("field.decimal-string", "" + path + "." + name, "Expected canonical unsigned 64-bit base-10 text or null.");
		};
		return text;
	}
	static timestampField(object, name, path) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		BundleManifestCodec.validateTimestamp(value, "" + path + "." + name);
		return value;
	}
	static validateTimestamp(value, path) {
		if (value == null || !BundleManifestCodec.validTimestamp(value)) {
			BundleManifestCodec.reject("field.timestamp", path, "Expected a canonical UTC timestamp.");
		};
	}
	static nullableTimestampField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		if (!BundleManifestCodec.validTimestamp(text)) {
			BundleManifestCodec.reject("field.timestamp", "" + path + "." + name, "Expected a canonical UTC timestamp or null.");
		};
		return text;
	}
	static nullableStringField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		} else {
			return BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		};
	}
	static relativePathField(object, name, path, allowRoot) {
		const value = BundleManifestCodec.nonEmptyField(object, name, path);
		BundleManifestCodec.validateRelativePath(value, "" + path + "." + name, allowRoot);
		return value;
	}
	static nullableRelativePathField(object, name, path) {
		let value = BundleManifestCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = BundleManifestCodec.nonEmptyString(value, "" + path + "." + name);
		BundleManifestCodec.validateRelativePath(text, "" + path + "." + name, false);
		return text;
	}
	static validateRelativePath(value, path, allowRoot) {
		if (value == ".") {
			if (allowRoot) {
				return;
			};
			BundleManifestCodec.reject("bundle.path.root", path, "The path must name an item below its logical root.");
		};
		if (value.indexOf("\\") >= 0) {
			BundleManifestCodec.reject("bundle.path.separator", path, "Use forward slashes in bundle paths.");
		};
		if (value.indexOf(String.fromCodePoint(0)) >= 0) {
			BundleManifestCodec.reject("bundle.path.nul", path, "A path must not contain a NUL byte.");
		};
		if (value.startsWith("/") || new EReg("^[A-Za-z]:", "").match(value) || value.startsWith("//")) {
			BundleManifestCodec.reject("bundle.path.absolute", path, "A bundle path must be relative.");
		};
		const segments = value.split("/");
		if (segments.length > 256) {
			BundleManifestCodec.reject("bundle.path.segment-count", path, "A path must contain at most " + 256 + " segments.");
		};
		let _g = 0;
		while (_g < segments.length) {
			const segment = segments[_g];
			++_g;
			if (segment.length == 0 || segment == "." || segment == "..") {
				BundleManifestCodec.reject("bundle.path.traversal", path, "A path must not contain empty, current, or parent segments.");
			};
			const utf8Bytes = BundleManifestCodec.validUnicodeUtf8Bytes(segment, path);
			if (segment.length > 255 || utf8Bytes > 255) {
				BundleManifestCodec.reject("bundle.path.segment-length", path, "A path segment exceeds the UTF-8 or UTF-16 length limit.");
			};
			if (String.prototype.normalize.call(segment, "NFC") != segment) {
				BundleManifestCodec.reject("bundle.path.normalization", path, "A path segment must use Unicode NFC.");
			};
			if (segment.indexOf(":") >= 0) {
				BundleManifestCodec.reject("bundle.path.alternate-stream", path, "A path segment must not contain a colon.");
			};
			if (BundleManifestCodec.hasWindowsForbiddenCharacter(segment, path)) {
				BundleManifestCodec.reject("bundle.path.windows-character", path, "A portable path segment must not contain Windows-reserved characters or control characters.");
			};
			if (segment.endsWith(".") || segment.endsWith(" ")) {
				BundleManifestCodec.reject("bundle.path.trailing-alias", path, "A path segment must not end with a dot or space.");
			};
			if (BundleManifestCodec.isWindowsDeviceName(segment)) {
				BundleManifestCodec.reject("bundle.path.device-name", path, "A path segment must not use a Windows device name.");
			};
		};
	}
	static hasWindowsForbiddenCharacter(value, path) {
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const unit = BundleManifestCodec.codeUnit(value, index, path);
			if (unit > 0 && unit < 32 || unit == 127 || unit == 60 || unit == 62 || unit == 34 || unit == 124 || unit == 63 || unit == 42) {
				return true;
			};
		};
		return false;
	}
	static validUnicodeUtf8Bytes(value, path) {
		let bytes = 0;
		let index = 0;
		while (index < value.length) {
			const first = BundleManifestCodec.codeUnit(value, index, path);
			if (first >= 55296 && first <= 56319) {
				if (index + 1 >= value.length) {
					return BundleManifestCodec.reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				const second = BundleManifestCodec.codeUnit(value, index + 1, path);
				if (second < 56320 || second > 57343) {
					return BundleManifestCodec.reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				bytes += 4;
				index += 2;
			} else {
				if (first >= 56320 && first <= 57343) {
					return BundleManifestCodec.reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				bytes += (first <= 127) ? 1 : (first <= 2047) ? 2 : 3;
				++index;
			};
		};
		return bytes;
	}
	static arrayField(object, name, path, reader) {
		const source = UnknownNarrow.array(BundleManifestCodec.required(object, name, path));
		if (source == null) {
			return BundleManifestCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		if (source.length > 100000) {
			BundleManifestCodec.reject("field.array", "" + path + "." + name, "The array must contain at most " + 100000 + " items.");
		};
		const result = [];
		let _g = 0;
		const _g1 = source.length;
		while (_g < _g1) {
			const index = _g++;
			result.push(reader(source[index], "" + path + "." + name + "[" + index + "]"));
		};
		return result;
	}
	static readVersion(object, path, schema, supportedMajor) {
		const value = BundleManifestCodec.nonEmptyField(object, "formatVersion", path);
		const pieces = value.split("@");
		if (pieces.length != 2 || pieces[0] != schema) {
			BundleManifestCodec.reject("version.schema", "" + path + ".formatVersion", "Expected schema \"" + schema + "\".");
		};
		const components = pieces[1].split(".");
		if (components.length < 1 || components.length > 2 || !BundleManifestCodec.canonicalDigits(components[0]) || components.length == 2 && !BundleManifestCodec.canonicalDigits(components[1])) {
			BundleManifestCodec.reject("version.syntax", "" + path + ".formatVersion", "Expected @<major> or @<major>.<minor>.");
		};
		if (components[0] != supportedMajor) {
			BundleManifestCodec.reject("version.major", "" + path + ".formatVersion", "Unsupported major version " + components[0] + ".");
		};
	}
	static canonicalDigits(value) {
		if (value.length == 0 || value.length > 1 && value.charAt(0) == "0") {
			return false;
		};
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			if ("0123456789".indexOf(value.charAt(index)) < 0) {
				return false;
			};
		};
		return true;
	}
	static compareDecimal(left, right) {
		if (left.length == right.length) {
			return ContractOrdering_Fields_.compareStrings(left, right);
		} else {
			const left1 = left.length;
			const right1 = right.length;
			if (left1 < right1) {
				return -1;
			} else if (left1 > right1) {
				return 1;
			} else {
				return 0;
			};
		};
	}

	/**
	 * Compares canonical UTC text after padding its optional fractional part.
	 */
	static compareTimestamp(left, right) {
		return ContractOrdering_Fields_.compareStrings(BundleManifestCodec.timestampOrderKey(left), BundleManifestCodec.timestampOrderKey(right));
	}
	static compareInt(left, right) {
		if (left < right) {
			return -1;
		} else if (left > right) {
			return 1;
		} else {
			return 0;
		};
	}
	static validTimestamp(value) {
		if (!BundleManifestCodec.UTC_TIMESTAMP.match(value)) {
			return false;
		};
		const dot = value.indexOf(".");
		if (dot >= 0 && value.charAt(value.length - 2) == "0") {
			return false;
		};
		const year = BundleManifestCodec.decimalSlice(value, 0, 4);
		const month = BundleManifestCodec.decimalSlice(value, 5, 2);
		const day = BundleManifestCodec.decimalSlice(value, 8, 2);
		const hour = BundleManifestCodec.decimalSlice(value, 11, 2);
		const minute = BundleManifestCodec.decimalSlice(value, 14, 2);
		const second = BundleManifestCodec.decimalSlice(value, 17, 2);
		if (month < 1 || month > 12 || hour > 23 || minute > 59 || second > 59) {
			return false;
		};
		if (day >= 1) {
			return day <= BundleManifestCodec.daysInMonth(year, month);
		} else {
			return false;
		};
	}
	static decimalSlice(value, start, length) {
		let result = 0;
		let _g = start;
		const _g1 = start + length;
		while (_g < _g1) {
			const index = _g++;
			result = result * 10 + BundleManifestCodec.codeUnit(value, index, "$.timestamp") - 48;
		};
		return result;
	}
	static daysInMonth(year, month) {
		switch (month) {
			case 2:
				if (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)) {
					return 29;
				} else {
					return 28;
				};
				break
			case 4:case 6:case 9:case 11:
				return 30;
				break
			default:
			return 31;
		};
	}
	static isLeapYear(year) {
		if (year % 4 == 0) {
			if (year % 100 == 0) {
				return year % 400 == 0;
			} else {
				return true;
			};
		} else {
			return false;
		};
	}
	static timestampOrderKey(value) {
		const withoutZone = HxOverrides.substr(value, 0, value.length - 1);
		const dot = withoutZone.indexOf(".");
		if (dot < 0) {
			return withoutZone + ".000000000";
		};
		const fraction = HxOverrides.substr(withoutZone, dot + 1, null);
		return HxOverrides.substr(withoutZone, 0, dot) + "." + StringTools.rpad(fraction, "0", 9);
	}
	static addDecimal(left, right) {
		let leftIndex = left.length - 1;
		let rightIndex = right.length - 1;
		let carry = 0;
		const reversed = [];
		while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
			const leftDigit = (leftIndex >= 0) ? BundleManifestCodec.decimalDigit(left, leftIndex) : 0;
			const rightDigit = (rightIndex >= 0) ? BundleManifestCodec.decimalDigit(right, rightIndex) : 0;
			const sum = leftDigit + rightDigit + carry;
			reversed.push(String.fromCodePoint((48 + sum % 10)));
			carry = sum / 10 | 0;
			--leftIndex;
			--rightIndex;
		};
		reversed.reverse();
		const result = reversed.join("");
		if (BundleManifestCodec.compareDecimal(result, "18446744073709551615") > 0) {
			BundleManifestCodec.reject("bundle.integrity.overflow", "$.integrity.totalPayloadBytes", "Declared payload bytes exceed unsigned 64-bit range.");
		};
		return result;
	}
	static decimalDigit(value, index) {
		return BundleManifestCodec.codeUnit(value, index, "$.integrity") - 48;
	}
	static codeUnit(value, index, path) {
		const _g = HxOverrides.cca(value, index);
		if (_g == null) {
			return BundleManifestCodec.reject("bundle.path.unicode", path, "A validated string contained an invalid code unit.");
		} else {
			const code = _g;
			return code;
		};
	}
	static reject(code, path, message) {
		throw Exception.thrown(new BundleDecodeAbort(new ContractDecodeError(code, path, message)));
	}
	static get __name__() {
		return "gamecarry.contracts.BundleManifestCodec"
	}
	get __class__() {
		return BundleManifestCodec
	}
}


BundleManifestCodec.MANIFEST_VERSION = "gamecarry.bundle-manifest@2"
BundleManifestCodec.CREATION_RECEIPT_VERSION = "gamecarry.bundle-creation-receipt@1"
BundleManifestCodec.VERIFICATION_RECEIPT_VERSION = "gamecarry.bundle-verification-receipt@1"
BundleManifestCodec.PUBLICATION_RECEIPT_VERSION = "gamecarry.bundle-publication-receipt@1"
BundleManifestCodec.CREATION_RECEIPT_PATH = "gamecarry/receipts/backup.json"
BundleManifestCodec.MAX_UNSIGNED_64 = "18446744073709551615"
BundleManifestCodec.MAX_ITEMS = 100000
BundleManifestCodec.MAX_PATH_SEGMENTS = 256
BundleManifestCodec.MAX_SEGMENT_UTF8_BYTES = 255
BundleManifestCodec.MAX_SEGMENT_UTF16_UNITS = 255
BundleManifestCodec.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._-]*$", "")
BundleManifestCodec.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
BundleManifestCodec.UTC_TIMESTAMP = new EReg("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]{1,9})?Z$", "")
BundleManifestCodec.WINDOWS_DEVICE = new EReg("^(con|conin\\$|conout\\$|prn|aux|nul|com[1-9\\u00b9\\u00b2\\u00b3]|lpt[1-9\\u00b9\\u00b2\\u00b3])(\\..*)?$", "i")
export const BundleDecodeAbort = Register.hxClasses()["gamecarry.contracts._BundleManifestCodec.BundleDecodeAbort"] =
class BundleDecodeAbort extends Register.inherits() {
	[Register.new](error) {
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._BundleManifestCodec.BundleDecodeAbort"
	}
	get __class__() {
		return BundleDecodeAbort
	}
}
BundleDecodeAbort.prototype.error = null;

//# sourceMappingURL=BundleManifestCodec.js.map
