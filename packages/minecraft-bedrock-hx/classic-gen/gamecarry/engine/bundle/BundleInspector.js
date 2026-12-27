import {EReg} from "../../../EReg.js"
import {Future} from "../../../tink/core/Future.js"
import {Outcome} from "../../../tink/core/Outcome.js"
import {BundleInspectionProblem} from "./BundleInspectionTypes.js"
import {Bytes} from "../../../haxe/io/Bytes.js"
import {ContractCodec} from "../../contracts/ContractCodec.js"
import {ContractOrdering_Fields_} from "../../contracts/ContractOrdering.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {Std} from "../../../Std.js"
import {Exception} from "../../../haxe/Exception.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * Strict read-only `.gpb` inspection boundary.
 *
 * It validates native observations and canonical metadata. It does not read or
 * hash payload bytes, so a successful summary is never verification evidence.
 */
export const BundleInspector = Register.hxClasses()["gamecarry.engine.bundle.BundleInspector"] =
class BundleInspector {

	/**
	 * Reads through one native port and validates only the returned candidate.
	 */
	static inspect(reader, source) {
		return Future.map(reader.observe(source), function (result) {
			switch (result._hx_index) {
				case 0:
					const observation = result.data;
					if (observation.source.providerId != source.providerId || observation.source.objectId != source.objectId) {
						return Outcome.Failure(new BundleInspectionProblem("sourceInvalid"));
					} else {
						return BundleInspector.inspectObservation(observation);
					};
					break
				case 1:
					const problem = result.failure;
					return Outcome.Failure(problem);
					break
			};
		});
	}

	/**
	 * Validates one logical provider/object identity before any host access.
	 */
	static sourceIsValid(source) {
		return BundleInspector.validSource(source);
	}

	/**
	 * Validates a complete native observation without performing host effects.
	 */
	static inspectObservation(observation) {
		const structuralProblem = BundleInspector.validateObservationStructure(observation);
		if (structuralProblem != null) {
			return Outcome.Failure(structuralProblem);
		};
		const manifestJson = observation.manifestJson;
		const digestText = observation.manifestDigestText;
		const creationJson = observation.creationReceiptJson;
		if (manifestJson == null || digestText == null || creationJson == null) {
			return Outcome.Failure(new BundleInspectionProblem("requiredEntryMissing"));
		};
		if (Bytes.ofString(manifestJson).length > 4194304 || Bytes.ofString(creationJson).length > 1048576 || Bytes.ofString(digestText).length > 71) {
			return Outcome.Failure(new BundleInspectionProblem("limitExceeded"));
		};
		if (!BundleInspector.DIGEST.match(digestText)) {
			return Outcome.Failure(new BundleInspectionProblem("metadataInvalid"));
		};
		let manifest;
		const _g = ContractCodec.bundleManifest(manifestJson);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				manifest = value;
				break
			case 1:
				const _g1 = _g.error;
				return Outcome.Failure(new BundleInspectionProblem("metadataInvalid"));
				break
		};
		let creation;
		const _g2 = ContractCodec.bundleCreationReceipt(creationJson);
		switch (_g2._hx_index) {
			case 0:
				const value1 = _g2.value;
				creation = value1;
				break
			case 1:
				const _g3 = _g2.error;
				return Outcome.Failure(new BundleInspectionProblem("metadataInvalid"));
				break
		};
		if (ContractCodec.encodeBundleManifest(manifest) != manifestJson || ContractCodec.encodeBundleCreationReceipt(creation) != creationJson) {
			return Outcome.Failure(new BundleInspectionProblem("metadataNonCanonical"));
		};
		const canonicalDigest = ContractCodec.bundleManifestDigest(manifest);
		if (digestText != canonicalDigest) {
			return Outcome.Failure(new BundleInspectionProblem("manifestDigestMismatch"));
		};
		const _g4 = ContractCodec.bundleLifecycle({"manifest": manifest, "creationReceipt": creation, "verificationReceipt": null, "publicationReceipt": null});
		switch (_g4._hx_index) {
			case 0:
				const _g5 = _g4.value;
				break
			case 1:
				const _g6 = _g4.error;
				return Outcome.Failure(new BundleInspectionProblem("creationReceiptMismatch"));
				break
		};
		const payloads = BundleInspector.declaredPayloads(manifest);
		payloads.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.archivePath, right.archivePath);
		});
		const _g7 = [];
		let _g8 = 0;
		while (_g8 < payloads.length) {
			const payload = payloads[_g8];
			++_g8;
			_g7.push(payload.archivePath);
		};
		const orderedPaths = _g7;
		orderedPaths.push("gamecarry/receipts/backup.json");
		orderedPaths.push("gamecarry/manifest.json");
		orderedPaths.push("gamecarry/manifest.sha256");
		if (orderedPaths.length != observation.entries.length) {
			return Outcome.Failure(new BundleInspectionProblem("declaredEntryMismatch"));
		};
		let _g9 = 0;
		const _g10 = orderedPaths.length;
		while (_g9 < _g10) {
			const index = _g9++;
			if (observation.entries[index].archivePath != orderedPaths[index]) {
				return Outcome.Failure(new BundleInspectionProblem("declaredEntryMismatch", index));
			};
		};
		const sizes = new StringMap();
		let _g11 = 0;
		while (_g11 < payloads.length) {
			const payload = payloads[_g11];
			++_g11;
			const v = payload.sizeBytes;
			sizes.set(payload.archivePath, v);
		};
		const v = Std.string(Bytes.ofString(creationJson).length);
		sizes.set("gamecarry/receipts/backup.json", v);
		const v1 = Std.string(Bytes.ofString(manifestJson).length);
		sizes.set("gamecarry/manifest.json", v1);
		const v2 = Std.string(Bytes.ofString(digestText).length);
		sizes.set("gamecarry/manifest.sha256", v2);
		let _g12 = 0;
		const _g13 = observation.entries.length;
		while (_g12 < _g13) {
			const index = _g12++;
			const entry = observation.entries[index];
			if (entry.uncompressedSizeBytes != sizes.get(entry.archivePath)) {
				return Outcome.Failure(new BundleInspectionProblem("declaredEntryMismatch", index));
			};
		};
		return Outcome.Success(BundleInspector.createSummary({"providerId": observation.source.providerId, "objectId": observation.source.objectId}, observation.archiveSizeBytes, observation.zip64Required, canonicalDigest, manifest, creation, observation.entries.length, orderedPaths));
	}

	/**
	 * Checks whether it is safe for a native reader to open metadata entries.
	 */
	static validateObservationStructure(observation) {
		if (observation.formatVersion != "gamecarry.bundle-archive-observation@1" || !BundleInspector.validSource(observation.source) || !BundleInspector.canonicalUnsigned64(observation.archiveSizeBytes)) {
			return new BundleInspectionProblem("sourceInvalid");
		};
		if (Bytes.ofString(observation.archiveComment).length > 0 || observation.entries.length > 100000) {
			return new BundleInspectionProblem("limitExceeded");
		};
		const exact = new StringMap();
		const aliases = new StringMap();
		const left = Std.string(observation.entries.length);
		let zip64Required = left.length > "65534".length || left.length == "65534".length && ContractOrdering_Fields_.compareStrings(left, "65534") > 0;
		let _g = 0;
		const _g1 = observation.entries.length;
		while (_g < _g1) {
			const index = _g++;
			const entry = observation.entries[index];
			const validation = BundleInspector.validateEntry(entry, index, observation.archiveSizeBytes, exact, aliases);
			if (validation != null) {
				return validation;
			};
			let tmp;
			let tmp1;
			const left = entry.compressedSizeBytes;
			if (!(left.length > "4294967294".length || left.length == "4294967294".length && ContractOrdering_Fields_.compareStrings(left, "4294967294") > 0)) {
				const left = entry.uncompressedSizeBytes;
				tmp1 = left.length > "4294967294".length || left.length == "4294967294".length && ContractOrdering_Fields_.compareStrings(left, "4294967294") > 0;
			} else {
				tmp1 = true;
			};
			if (!tmp1) {
				const left = entry.relativeOffsetBytes;
				tmp = left.length > "4294967294".length || left.length == "4294967294".length && ContractOrdering_Fields_.compareStrings(left, "4294967294") > 0;
			} else {
				tmp = true;
			};
			if (tmp) {
				zip64Required = true;
			};
		};
		if (observation.zip64Required != zip64Required) {
			return new BundleInspectionProblem("archiveMalformed");
		};
		return null;
	}
	static validateEntry(entry, index, archiveSizeBytes, exact, aliases) {
		let alias;
		const _g = ContractCodec.bundleArchivePathAlias(entry.archivePath);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				alias = value;
				break
			case 1:
				const _g1 = _g.error;
				return new BundleInspectionProblem("entryPathInvalid", index);
				break
		};
		if (exact.exists(entry.archivePath)) {
			return new BundleInspectionProblem("entryDuplicate", index);
		};
		if (aliases.exists(alias)) {
			return new BundleInspectionProblem("entryAliasCollision", index);
		};
		exact.set(entry.archivePath, index);
		aliases.set(alias, index);
		if (entry.kind != "file") {
			return new BundleInspectionProblem("entryKindUnsupported", index);
		};
		if (entry.encrypted) {
			return new BundleInspectionProblem("entryEncrypted", index);
		};
		if (!entry.utf8Name) {
			return new BundleInspectionProblem("entryNameEncoding", index);
		};
		if (entry.compressionMethod != 0 && entry.compressionMethod != 8) {
			return new BundleInspectionProblem("entryCompressionUnsupported", index);
		};
		let tmp;
		if (!(!BundleInspector.canonicalUnsigned64(entry.compressedSizeBytes) || !BundleInspector.canonicalUnsigned64(entry.uncompressedSizeBytes) || !BundleInspector.canonicalUnsigned64(entry.relativeOffsetBytes))) {
			const left = entry.relativeOffsetBytes;
			tmp = left.length > archiveSizeBytes.length || left.length == archiveSizeBytes.length && ContractOrdering_Fields_.compareStrings(left, archiveSizeBytes) > 0;
		} else {
			tmp = true;
		};
		if (tmp || !BundleInspector.CRC32.match(entry.crc32)) {
			return new BundleInspectionProblem("archiveMalformed", index);
		};
		return null;
	}

	/**
	 * Owns canonical text in lexical closures and freezes the public method table.
	 * No canonical text or mutable array becomes a public backing property.
	 */
	static createSummary(source, archiveSizeBytes, zip64Required, manifestDigest, manifest, creationReceipt, archiveEntryCount, entryPaths) {
		let ownedSource_providerId;
		let ownedSource_objectId;
		ownedSource_providerId = source.providerId;
		ownedSource_objectId = source.objectId;
		const canonicalManifest = ContractCodec.encodeBundleManifest(manifest);
		const canonicalCreationReceipt = ContractCodec.encodeBundleCreationReceipt(creationReceipt);
		const ownedEntryPaths = entryPaths.slice();
		const decodeManifest = function () {
			const _g = ContractCodec.bundleManifest(canonicalManifest);
			switch (_g._hx_index) {
				case 0:
					const value = _g.value;
					return value;
					break
				case 1:
					const _g1 = _g.error;
					throw Exception.thrown("Internal bundle inspection manifest invariant failed.");
					break
			};
		};
		const decodeCreationReceipt = function () {
			const _g = ContractCodec.bundleCreationReceipt(canonicalCreationReceipt);
			switch (_g._hx_index) {
				case 0:
					const value = _g.value;
					return value;
					break
				case 1:
					const _g1 = _g.error;
					throw Exception.thrown("Internal bundle inspection receipt invariant failed.");
					break
			};
		};
		const toWire = function () {
			return {"outcome": "inspected", "source": {"providerId": ownedSource_providerId, "objectId": ownedSource_objectId}, "archiveSizeBytes": archiveSizeBytes, "zip64Required": zip64Required, "encrypted": false, "manifestDigest": manifestDigest, "manifest": decodeManifest(), "creationReceipt": decodeCreationReceipt(), "archiveEntryCount": archiveEntryCount, "entryPaths": ownedEntryPaths.slice()};
		};
		const summary = {"outcome": function () {
			return "inspected";
		}, "source": function () {
			return {"providerId": ownedSource_providerId, "objectId": ownedSource_objectId};
		}, "archiveSizeBytes": function () {
			return archiveSizeBytes;
		}, "zip64Required": function () {
			return zip64Required;
		}, "encrypted": function () {
			return false;
		}, "manifestDigest": function () {
			return manifestDigest;
		}, "manifest": decodeManifest, "creationReceipt": decodeCreationReceipt, "archiveEntryCount": function () {
			return archiveEntryCount;
		}, "entryPaths": function () {
			return ownedEntryPaths.slice();
		}, "toJSON": toWire};
		return Object.freeze(summary);
	}
	static declaredPayloads(manifest) {
		const result = [];
		let _g = 0;
		const _g1 = manifest.artifacts;
		while (_g < _g1.length) {
			const artifact = _g1[_g];
			++_g;
			let _g2 = 0;
			const _g3 = artifact.rawEntries;
			while (_g2 < _g3.length) {
				const entry = _g3[_g2];
				++_g2;
				result.push({"archivePath": entry.archivePath, "sizeBytes": entry.sizeBytes});
			};
			let _g4 = 0;
			const _g5 = artifact.portableProjections;
			while (_g4 < _g5.length) {
				const projection = _g5[_g4];
				++_g4;
				let _g = 0;
				const _g1 = projection.entries;
				while (_g < _g1.length) {
					const entry = _g1[_g];
					++_g;
					result.push({"archivePath": entry.archivePath, "sizeBytes": entry.sizeBytes});
				};
			};
		};
		return result;
	}
	static validSource(source) {
		if (source.providerId.length == 0 || source.providerId.length > 128 || !BundleInspector.IDENTIFIER.match(source.providerId) || source.objectId.length == 0 || source.objectId.length > 1024) {
			return false;
		};
		return !BundleInspector.CONTROL_UNIT.match(source.objectId);
	}
	static canonicalUnsigned64(value) {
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
		if (value.length >= "18446744073709551615".length) {
			if (value.length == "18446744073709551615".length) {
				return ContractOrdering_Fields_.compareStrings(value, "18446744073709551615") <= 0;
			} else {
				return false;
			};
		} else {
			return true;
		};
	}
	static decimalGreaterThan(left, right) {
		if (left.length <= right.length) {
			if (left.length == right.length) {
				return ContractOrdering_Fields_.compareStrings(left, right) > 0;
			} else {
				return false;
			};
		} else {
			return true;
		};
	}
	static utf8Length(value) {
		return Bytes.ofString(value).length;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleInspector"
	}
	get __class__() {
		return BundleInspector
	}
}


BundleInspector.OBSERVATION_VERSION = "gamecarry.bundle-archive-observation@1"
BundleInspector.MANIFEST_PATH = "gamecarry/manifest.json"
BundleInspector.MANIFEST_DIGEST_PATH = "gamecarry/manifest.sha256"
BundleInspector.MAX_ENTRIES = 100000
BundleInspector.MAX_MANIFEST_BYTES = 4194304
BundleInspector.MAX_CREATION_RECEIPT_BYTES = 1048576
BundleInspector.MAX_DIGEST_BYTES = 71
BundleInspector.MAX_UNSIGNED_64 = "18446744073709551615"
BundleInspector.CLASSIC_ZIP_ENTRY_COUNT_MAX = "65534"
BundleInspector.CLASSIC_ZIP_FIELD_MAX = "4294967294"
BundleInspector.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._-]*$", "")
BundleInspector.CONTROL_UNIT = new EReg("[\\x00-\\x1f\\x7f]", "")
BundleInspector.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
BundleInspector.CRC32 = new EReg("^[0-9a-f]{8}$", "")
//# sourceMappingURL=BundleInspector.js.map
