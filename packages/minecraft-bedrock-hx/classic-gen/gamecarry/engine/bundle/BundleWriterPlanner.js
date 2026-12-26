import {BundleManifestCodec} from "../../contracts/BundleManifestCodec.js"
import {ContractOrdering_Fields_} from "../../contracts/ContractOrdering.js"
import {Outcome} from "../../../tink/core/Outcome.js"
import {BundleWritePlan, BundleWriteProblem} from "./BundleWriterTypes.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * Pure admission step for one deterministic streaming ZIP attempt.
 */
export const BundleWriterPlanner = Register.hxClasses()["gamecarry.engine.bundle.BundleWriterPlanner"] =
class BundleWriterPlanner {
	static prepare(manifest, creationReceipt, compression) {
		const lifecycle = BundleManifestCodec.validateLifecycle({"manifest": manifest, "creationReceipt": creationReceipt, "verificationReceipt": null, "publicationReceipt": null});
		switch (lifecycle._hx_index) {
			case 0:
				const owned = lifecycle.value;
				const payloads = BundleWriterPlanner.payloadExpectations(owned.manifest);
				payloads.sort(function (left, right) {
					return ContractOrdering_Fields_.compareStrings(left.archivePath, right.archivePath);
				});
				return Outcome.Success(new BundleWritePlan(compression, owned.manifest, owned.creationReceipt, payloads));
				break
			case 1:
				const _g = lifecycle.error;
				return Outcome.Failure(new BundleWriteProblem("requestInvalid"));
				break
		};
	}
	static payloadExpectations(manifest) {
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
				result.push({"archivePath": entry.archivePath, "sizeBytes": entry.sizeBytes, "sha256": entry.sha256});
			};
			let _g4 = 0;
			const _g5 = artifact.portableProjections;
			while (_g4 < _g5.length) {
				const projection = _g5[_g4];
				++_g4;
				if (projection.validation == "passed") {
					let _g = 0;
					const _g1 = projection.entries;
					while (_g < _g1.length) {
						const entry = _g1[_g];
						++_g;
						result.push({"archivePath": entry.archivePath, "sizeBytes": entry.sizeBytes, "sha256": entry.sha256});
					};
				};
			};
		};
		return result;
	}
	static get __name__() {
		return "gamecarry.engine.bundle.BundleWriterPlanner"
	}
	get __class__() {
		return BundleWriterPlanner
	}
}

//# sourceMappingURL=BundleWriterPlanner.js.map
