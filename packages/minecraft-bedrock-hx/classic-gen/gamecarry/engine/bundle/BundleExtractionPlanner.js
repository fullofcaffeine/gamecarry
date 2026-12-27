import {BundleInspector} from "./BundleInspector.js"
import {PortableNames} from "./PortableNames.js"
import {ContractOrdering_Fields_} from "../../contracts/ContractOrdering.js"
import {BundleManifestCodec} from "../../contracts/BundleManifestCodec.js"
import {Outcome} from "../../../tink/core/Outcome.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BundleExtractionProblemKind = Register.hxClasses()["gamecarry.engine.bundle._BundleExtractionPlanner.BundleExtractionProblemKind"] =
class BundleExtractionProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.engine.bundle._BundleExtractionPlanner.BundleExtractionProblemKind_Impl_"
	}
	get __class__() {
		return BundleExtractionProblemKind
	}
}


BundleExtractionProblemKind.LimitsInvalid = "limitsInvalid"
BundleExtractionProblemKind.LayoutUnsupported = "layoutUnsupported"
BundleExtractionProblemKind.PathInvalid = "pathInvalid"
BundleExtractionProblemKind.PathRepeated = "pathRepeated"
BundleExtractionProblemKind.PathCollision = "pathCollision"
BundleExtractionProblemKind.TooManyEntries = "tooManyEntries"
BundleExtractionProblemKind.FileTooLarge = "fileTooLarge"
BundleExtractionProblemKind.TotalTooLarge = "totalTooLarge"
/**
 * One typed refusal. `path` is relative, or `null` when the text is no valid relative path.
 */
export const BundleExtractionProblem = Register.hxClasses()["gamecarry.engine.bundle.BundleExtractionProblem"] =
class BundleExtractionProblem extends Register.inherits() {
	[Register.new](kind, path) {
		this.kind = kind;
		this.code = "bundle.extraction." + kind;
		this.path = (path == null) ? null : path;
		let tmp;
		switch (kind) {
			case "fileTooLarge":
				tmp = "The bundle has a file that is larger than the limit allows.";
				break
			case "layoutUnsupported":
				tmp = "This bundle has more than one item, or a converted copy. GameCarry can extract only one original folder.";
				break
			case "limitsInvalid":
				tmp = "The extraction limits are invalid.";
				break
			case "pathCollision":
				tmp = "The bundle has two names that differ only in letter case. Some systems cannot store both.";
				break
			case "pathInvalid":
				tmp = "The bundle has a file path that is not safe.";
				break
			case "pathRepeated":
				tmp = "The bundle uses one path for two files, or for a file and a folder.";
				break
			case "tooManyEntries":
				tmp = "The bundle has more files and folders than the limit allows.";
				break
			case "totalTooLarge":
				tmp = "The files in the bundle are together larger than the limit allows.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleExtractionProblem"
	}
	get __class__() {
		return BundleExtractionProblem
	}
}
BundleExtractionProblem.prototype.kind = null;
BundleExtractionProblem.prototype.code = null;
BundleExtractionProblem.prototype.message = null;
BundleExtractionProblem.prototype.path = null;

/**
 * Decides which files and folders one bundle becomes.
 *
 * Why: a manifest comes from a file that anybody can write. The manifest codec
 * checks each path alone. It does not see that `Save/a` and `save/b` need two
 * folders that Windows cannot keep apart, or that `a` is a file and `a/b` needs
 * a folder with that name.
 *
 * What: each raw payload goes to its `sourceRelativePath`, so the new folder has
 * the layout of the original folder. The plan covers every payload, or there is
 * no plan. So a bundle with two artifacts or a portable copy is refused.
 *
 * How: `PortableNames` applies the same path rules as the backup planner. The
 * planner has no file handle and does not know the destination.
 */
export const BundleExtractionPlanner = Register.hxClasses()["gamecarry.engine.bundle.BundleExtractionPlanner"] =
class BundleExtractionPlanner {

	/**
	 * The limits of `SelectedFolderReader`, so each backup it can make fits.
	 */
	static defaultLimits() {
		return {"maxEntries": 100000, "maxFileBytes": "4294967296", "maxTotalBytes": "68719476736"};
	}
	static plan(manifest, limits) {
		if (limits.maxEntries < 1 || !BundleInspector.canonicalUnsigned64(limits.maxFileBytes) || !BundleInspector.canonicalUnsigned64(limits.maxTotalBytes)) {
			return BundleExtractionPlanner.refuse("limitsInvalid");
		};
		if (manifest.artifacts.length != 1) {
			return BundleExtractionPlanner.refuse("layoutUnsupported");
		};
		const artifact = manifest.artifacts[0];
		let _g = 0;
		const _g1 = artifact.portableProjections;
		while (_g < _g1.length) {
			const projection = _g1[_g];
			++_g;
			if (projection.entries.length > 0) {
				return BundleExtractionPlanner.refuse("layoutUnsupported");
			};
		};
		const names = new PortableNames();
		const files = [];
		let _g2 = 0;
		const _g3 = artifact.rawEntries;
		while (_g2 < _g3.length) {
			const entry = _g3[_g2];
			++_g2;
			const _g = names.addFile(entry.sourceRelativePath);
			if (_g != null) {
				switch (_g._hx_index) {
					case 0:
						return BundleExtractionPlanner.refuse("pathInvalid");
						break
					case 1:
						const path = _g.path;
						return BundleExtractionPlanner.refuse("pathRepeated", path);
						break
					case 2:
						const path1 = _g.path;
						return BundleExtractionPlanner.refuse("pathCollision", path1);
						break
				};
			};
			if (names.count > limits.maxEntries) {
				return BundleExtractionPlanner.refuse("tooManyEntries");
			};
			const left = entry.sizeBytes;
			const right = limits.maxFileBytes;
			if (left.length > right.length || left.length == right.length && ContractOrdering_Fields_.compareStrings(left, right) > 0) {
				return BundleExtractionPlanner.refuse("fileTooLarge", entry.sourceRelativePath);
			};
			files.push({"archivePath": entry.archivePath, "path": entry.sourceRelativePath, "sizeBytes": entry.sizeBytes, "sha256": entry.sha256});
		};
		const _g4 = [];
		let _g5 = 0;
		while (_g5 < files.length) {
			const file = files[_g5];
			++_g5;
			_g4.push(file.sizeBytes);
		};
		const _g6 = BundleManifestCodec.totalPayloadBytes(_g4);
		switch (_g6._hx_index) {
			case 0:
				const totalBytes = _g6.value;
				const right = limits.maxTotalBytes;
				if (totalBytes.length > right.length || totalBytes.length == right.length && ContractOrdering_Fields_.compareStrings(totalBytes, right) > 0) {
					return BundleExtractionPlanner.refuse("totalTooLarge");
				};
				const tmp = names.folders();
				const _g7 = [];
				let _g8 = 0;
				const _g9 = manifest.exclusions;
				while (_g8 < _g9.length) {
					const value = _g9[_g8];
					++_g8;
					_g7.push({"exclusionId": value.exclusionId, "artifactId": value.artifactId, "relativePath": value.relativePath, "reason": value.reason, "message": value.message});
				};
				return Outcome.Success({"files": files, "folders": tmp, "totalBytes": totalBytes, "exclusions": _g7});
				break
			case 1:
				const _g10 = _g6.error;
				return BundleExtractionPlanner.refuse("totalTooLarge");
				break
		};
	}

	/**
	 * True when `entries` are the planned files: the same paths, sizes, and digests
	 * in the order of the plan, and no other entry. The caller read the entries
	 * back from an archive that it wrote.
	 */
	static hasExactly(plan, entries) {
		if (entries.length != plan.files.length) {
			return false;
		};
		let _g = 0;
		const _g1 = entries.length;
		while (_g < _g1) {
			const index = _g++;
			const file = plan.files[index];
			const entry = entries[index];
			if (entry.archivePath != file.path || entry.sizeBytes != file.sizeBytes || entry.sha256 != file.sha256) {
				return false;
			};
		};
		return true;
	}
	static refuse(kind, path) {
		return Outcome.Failure(new BundleExtractionProblem(kind, path));
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleExtractionPlanner"
	}
	get __class__() {
		return BundleExtractionPlanner
	}
}

//# sourceMappingURL=BundleExtractionPlanner.js.map
