import {Outcome} from "../../../tink/core/Outcome.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {BundleManifestCodec} from "../../contracts/BundleManifestCodec.js"
import {ContractOrdering_Fields_} from "../../contracts/ContractOrdering.js"
import {TextDigest_Fields_} from "../../contracts/TextDigest.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const RawBundlePlanProblemKind = Register.hxClasses()["gamecarry.engine.bundle._RawBundlePlanner.RawBundlePlanProblemKind"] =
class RawBundlePlanProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.engine.bundle._RawBundlePlanner.RawBundlePlanProblemKind_Impl_"
	}
	get __class__() {
		return RawBundlePlanProblemKind
	}
}


RawBundlePlanProblemKind.RequestInvalid = "requestInvalid"
RawBundlePlanProblemKind.ObservationInvalid = "observationInvalid"
RawBundlePlanProblemKind.PathCollision = "pathCollision"
/**
 * One typed refusal. `path` is relative to the observed folder. It is `null`
 * when the text is not a valid relative path, because it could be a host path.
 */
export const RawBundlePlanProblem = Register.hxClasses()["gamecarry.engine.bundle.RawBundlePlanProblem"] =
class RawBundlePlanProblem extends Register.inherits() {
	[Register.new](kind, path) {
		this.kind = kind;
		this.code = "bundle.plan." + kind;
		this.path = (path == null) ? null : path;
		let tmp;
		switch (kind) {
			case "observationInvalid":
				tmp = "The folder observation is invalid.";
				break
			case "pathCollision":
				tmp = "Two files or folders have names that differ only in letter case. Some systems cannot store both.";
				break
			case "requestInvalid":
				tmp = "The bundle plan request is invalid.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.RawBundlePlanProblem"
	}
	get __class__() {
		return RawBundlePlanProblem
	}
}
RawBundlePlanProblem.prototype.kind = null;
RawBundlePlanProblem.prototype.code = null;
RawBundlePlanProblem.prototype.message = null;
RawBundlePlanProblem.prototype.path = null;

/**
 * Turns one observed folder into the manifest and receipt of a raw bundle.
 *
 * Why: a bundle must account for every entry of its source folder. That rule
 * and the archive layout are the same for each game, so a game package must not
 * repeat them.
 *
 * What: each file becomes one raw payload entry or one stated exclusion. The
 * bundle format stores files only, so a directory that has no payload file is
 * also a stated exclusion.
 *
 * How: the planner sorts its own copies, so the input order has no effect. It
 * derives archive paths, totals, and digests. The strict manifest codec then
 * checks the complete result. The planner has no clock, file handle, or path to
 * the real folder.
 */
export const RawBundlePlanner = Register.hxClasses()["gamecarry.engine.bundle.RawBundlePlanner"] =
class RawBundlePlanner {
	static plan(request) {
		const files = RawBundlePlanner.orderedFiles(request.files);
		const directories = RawBundlePlanner.orderedDirectories(request.directories);
		const problem = RawBundlePlanner.observationProblem(files, directories);
		if (problem != null) {
			return Outcome.Failure(problem);
		};
		const omitted = new StringMap();
		let _g = 0;
		const _g1 = request.omissions;
		while (_g < _g1.length) {
			const omission = _g1[_g];
			++_g;
			if (omitted.exists(omission.path)) {
				return Outcome.Failure(new RawBundlePlanProblem("requestInvalid"));
			};
			omitted.set(omission.path, omission);
		};
		const artifactId = request.artifact.artifactId;
		const exclusions = [];
		const included = [];
		const occupied = new StringMap();
		let _g2 = 0;
		while (_g2 < files.length) {
			const file = files[_g2];
			++_g2;
			const omission = omitted.get(file.path);
			if (omission == null) {
				included.push(file);
				RawBundlePlanner.markParents(file.path, occupied);
			} else {
				exclusions.push({"exclusionId": "omitted-file-" + (exclusions.length + 1), "artifactId": artifactId, "relativePath": file.path, "reason": omission.reason, "message": omission.message});
			};
		};
		if (exclusions.length != request.omissions.length) {
			return Outcome.Failure(new RawBundlePlanProblem("requestInvalid"));
		};
		let emptyFolders = 0;
		let _g3 = 0;
		while (_g3 < directories.length) {
			const directory = directories[_g3];
			++_g3;
			if (!occupied.exists(directory)) {
				exclusions.push({"exclusionId": "folder-" + ++emptyFolders, "artifactId": artifactId, "relativePath": directory, "reason": "unsupported", "message": "This folder has no file in the backup, and the bundle format stores files only."});
			};
		};
		const _g4 = [];
		let _g5 = 0;
		while (_g5 < included.length) {
			const file = included[_g5];
			++_g5;
			_g4.push(file.sizeBytes);
		};
		const _g6 = BundleManifestCodec.totalPayloadBytes(_g4);
		switch (_g6._hx_index) {
			case 0:
				const totalBytes = _g6.value;
				return RawBundlePlanner.assemble(request, files, directories, included, exclusions, totalBytes);
				break
			case 1:
				const _g7 = _g6.error;
				return Outcome.Failure(new RawBundlePlanProblem("observationInvalid"));
				break
		};
	}

	/**
	 * Tells whether `plan` is complete for this observation of its folder. An
	 * older plan does not name a newer file, so a backup would omit that file and
	 * not say so. A changed payload list could omit a file in the same way.
	 */
	static isPlanOf(plan, files, directories) {
		if (plan.manifest.provenance.sourceObservationDigest != RawBundlePlanner.observationDigest(RawBundlePlanner.orderedFiles(files), RawBundlePlanner.orderedDirectories(directories))) {
			return false;
		};
		const expected = RawBundlePlanner.payloadLocations(plan.manifest);
		if (plan.payloads.length != expected.length) {
			return false;
		};
		let _g = 0;
		const _g1 = expected.length;
		while (_g < _g1) {
			const index = _g++;
			if (plan.payloads[index].sourcePath != expected[index].sourcePath || plan.payloads[index].archivePath != expected[index].archivePath) {
				return false;
			};
		};
		return true;
	}
	static orderedFiles(values) {
		const _g = [];
		let _g1 = 0;
		const _g2 = values.slice();
		while (_g1 < _g2.length) {
			const file = _g2[_g1];
			++_g1;
			_g.push({"path": file.path, "sizeBytes": file.sizeBytes, "sha256": file.sha256});
		};
		const files = _g;
		files.sort(function (left, right) {
			return ContractOrdering_Fields_.compareStrings(left.path, right.path);
		});
		return files;
	}
	static orderedDirectories(values) {
		const directories = values.slice();
		directories.sort(ContractOrdering_Fields_.compareStrings);
		return directories;
	}

	/**
	 * Both lists must be in order, so that one folder always has one digest.
	 */
	static observationDigest(files, directories) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(JSON.stringify({"format": "gamecarry.raw-bundle-observation@1", "files": files, "directories": directories}));
	}
	static payloadLocations(manifest) {
		const _g = [];
		let _g1 = 0;
		const _g2 = manifest.artifacts;
		while (_g1 < _g2.length) {
			const artifact = _g2[_g1];
			++_g1;
			let _g3 = 0;
			const _g4 = artifact.rawEntries;
			while (_g3 < _g4.length) {
				const entry = _g4[_g3];
				++_g3;
				_g.push({"sourcePath": entry.sourceRelativePath, "archivePath": entry.archivePath});
			};
		};
		return _g;
	}
	static assemble(request, files, directories, included, exclusions, totalBytes) {
		const creation = request.creation;
		const prefix = "raw/" + request.artifact.artifactId + "/";
		const entryCount = (included.length == null) ? "null" : "" + included.length;
		const request1 = request.artifact.artifactId;
		const request2 = request.artifact.kind;
		const request3 = request.artifact.displayName;
		const request4 = request.artifact.portability;
		const request5 = request.artifact.sensitivity;
		const artifact = {"logicalRootId": request.artifact.logicalRootId, "relativePath": ".", "observedModifiedAt": null, "observedSizeBytes": totalBytes, "observedDigest": null};
		const _g = [];
		let _g1 = 0;
		while (_g1 < included.length) {
			const file = included[_g1];
			++_g1;
			_g.push({"archivePath": prefix + file.path, "sourceRelativePath": file.path, "sizeBytes": file.sizeBytes, "sha256": file.sha256, "modifiedAt": null});
		};
		const artifact1 = {"artifactId": request1, "kind": request2, "displayName": request3, "portability": request4, "sensitivity": request5, "source": artifact, "rawEntries": _g, "portableProjections": [], "compatibility": []};
		const source = {"installationId": request.source.installationId, "gameId": request.source.gameId, "edition": request.source.edition, "gameVersion": request.source.gameVersion, "channel": request.source.channel, "platform": request.source.platform};
		const plugin = {"id": request.plugin.id, "version": request.plugin.version, "digest": request.plugin.digest};
		const warnings = RawBundlePlanner.orderedWarnings(request.warnings);
		const sourceObservationDigest = RawBundlePlanner.observationDigest(files, directories);
		const planDigest = "sha256:" + TextDigest_Fields_.sha256Hex(JSON.stringify({"format": "gamecarry.raw-bundle-plan@1", "sourceObservationDigest": sourceObservationDigest, "implementationDigest": creation.implementationDigest, "engineVersion": creation.engineVersion, "source": source, "plugin": plugin, "backupMode": request.backupMode, "artifact": artifact1, "exclusions": exclusions, "warnings": warnings}));
		const _g2 = BundleManifestCodec.checkedCreationReceipt({"formatVersion": "gamecarry.bundle-creation-receipt@1", "receiptId": creation.creationReceiptId, "operationId": creation.operationId, "bundleId": creation.bundleId, "planDigest": planDigest, "startedAt": creation.createdAt, "finishedAt": creation.createdAt, "outcome": "emitted", "emittedEntryCount": entryCount, "emittedPayloadBytes": totalBytes, "warnings": []});
		switch (_g2._hx_index) {
			case 0:
				const receipt = _g2.value;
				return RawBundlePlanner.checked({"formatVersion": "gamecarry.bundle-manifest@2", "bundleId": creation.bundleId, "createdAt": creation.createdAt, "engineVersion": creation.engineVersion, "source": source, "plugin": plugin, "backupMode": request.backupMode, "artifacts": [artifact1], "exclusions": exclusions, "warnings": warnings, "provenance": {"planDigest": planDigest, "sourceObservationDigest": sourceObservationDigest, "implementationDigest": creation.implementationDigest}, "creationReceipt": {"receiptId": receipt.receiptId, "archivePath": "gamecarry/receipts/backup.json", "digest": BundleManifestCodec.creationReceiptDigest(receipt)}, "integrity": {"algorithm": "sha256", "payloadEntryCount": entryCount, "totalPayloadBytes": totalBytes}}, receipt);
				break
			case 1:
				const _g3 = _g2.error;
				return Outcome.Failure(new RawBundlePlanProblem("requestInvalid"));
				break
		};
	}

	/**
	 * Runs the same check as `BundleWriterPlanner.prepare` and keeps its copies.
	 */
	static checked(manifest, receipt) {
		const _g = BundleManifestCodec.validateLifecycle({"manifest": manifest, "creationReceipt": receipt, "verificationReceipt": null, "publicationReceipt": null});
		switch (_g._hx_index) {
			case 0:
				const owned = _g.value;
				return Outcome.Success({"manifest": owned.manifest, "creationReceipt": owned.creationReceipt, "payloads": RawBundlePlanner.payloadLocations(owned.manifest)});
				break
			case 1:
				const _g1 = _g.error;
				return Outcome.Failure(new RawBundlePlanProblem("requestInvalid"));
				break
		};
	}

	/**
	 * Finds the first entry that no real, portable folder can have.
	 */
	static observationProblem(files, directories) {
		const names = new ObservedNames();
		let _g = 0;
		while (_g < files.length) {
			const file = files[_g];
			++_g;
			const problem = names.addFile(file.path);
			if (problem != null) {
				return problem;
			};
			const _g1 = BundleManifestCodec.totalPayloadBytes([file.sizeBytes]);
			const _g2 = BundleManifestCodec.payloadDigest(file.sha256);
			if (_g1._hx_index == 0) {
				const _g = _g1.value;
				if (_g2._hx_index == 0) {
					const _g = _g2.value;
				} else {
					return new RawBundlePlanProblem("observationInvalid", file.path);
				};
			} else {
				return new RawBundlePlanProblem("observationInvalid", file.path);
			};
		};
		let _g1 = 0;
		const _g2 = directories.length;
		while (_g1 < _g2) {
			const index = _g1++;
			const problem = names.addFolder(directories[index]);
			if (problem != null) {
				return problem;
			};
			if (index > 0 && directories[index] == directories[index - 1]) {
				return new RawBundlePlanProblem("observationInvalid", directories[index]);
			};
		};
		return null;
	}
	static markParents(path, occupied) {
		let end = path.lastIndexOf("/");
		while (end > 0) {
			const parent = HxOverrides.substr(path, 0, end);
			if (occupied.exists(parent)) {
				return;
			};
			occupied.set(parent, true);
			end = parent.lastIndexOf("/");
		};
	}
	static orderedWarnings(values) {
		const _g = [];
		let _g1 = 0;
		const _g2 = values;
		while (_g1 < _g2.length) {
			const value = _g2[_g1];
			++_g1;
			_g.push({"code": value.code, "artifactId": value.artifactId, "message": value.message});
		};
		const result = _g;
		result.sort(function (left, right) {
			const byCode = ContractOrdering_Fields_.compareStrings(left.code, right.code);
			if (byCode != 0) {
				return byCode;
			};
			const tmp = left.artifactId;
			const tmp1 = right.artifactId;
			const byArtifact = ContractOrdering_Fields_.compareStrings((tmp != null) ? tmp : "", (tmp1 != null) ? tmp1 : "");
			if (byArtifact != 0) {
				return byArtifact;
			} else {
				return ContractOrdering_Fields_.compareStrings(left.message, right.message);
			};
		});
		return result;
	}
	static digest(text) {
		return "sha256:" + TextDigest_Fields_.sha256Hex(text);
	}
	static get __name__() {
		return "gamecarry.engine.bundle.RawBundlePlanner"
	}
	get __class__() {
		return RawBundlePlanner
	}
}


RawBundlePlanner.OBSERVATION_FORMAT = "gamecarry.raw-bundle-observation@1"
RawBundlePlanner.PLAN_FORMAT = "gamecarry.raw-bundle-plan@1"
/**
 * Every name in one folder, in one map.
 *
 * Some systems treat `Save` and `save` as one name. A bundle that has both can
 * lose data on such a system, for two files, two folders, or one of each. A
 * file also names its parent folders, so the map contains them too.
 */
export const ObservedNames = Register.hxClasses()["gamecarry.engine.bundle._RawBundlePlanner.ObservedNames"] =
class ObservedNames extends Register.inherits() {
	[Register.new]() {
		this.owners = new StringMap();
	}
	addFile(path) {
		return this.add(path, false);
	}

	/**
	 * The same folder can come from the folder list and from each of its files.
	 */
	addFolder(path) {
		return this.add(path, true);
	}
	add(path, isFolder) {
		const _g = BundleManifestCodec.archivePathAlias(path);
		switch (_g._hx_index) {
			case 0:
				const alias = _g.value;
				const owner = this.owners.get(alias);
				if (owner != null && owner.path == path) {
					if (isFolder && owner.isFolder) {
						return null;
					} else {
						return new RawBundlePlanProblem("observationInvalid", path);
					};
				};
				const end = path.lastIndexOf("/");
				const parentProblem = (end < 0) ? null : this.addFolder(HxOverrides.substr(path, 0, end));
				if (parentProblem != null) {
					return parentProblem;
				};
				if (owner != null) {
					return new RawBundlePlanProblem("pathCollision", path);
				};
				const v = {"path": path, "isFolder": isFolder};
				this.owners.set(alias, v);
				return null;
				break
			case 1:
				const _g1 = _g.error;
				return new RawBundlePlanProblem("observationInvalid");
				break
		};
	}
	static get __name__() {
		return "gamecarry.engine.bundle._RawBundlePlanner.ObservedNames"
	}
	get __class__() {
		return ObservedNames
	}
}
ObservedNames.prototype.owners = null;

//# sourceMappingURL=RawBundlePlanner.js.map