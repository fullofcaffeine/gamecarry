import {BedrockDataFolder_Fields_} from "./BedrockDataFolder.js"
import {BedrockDiscoveryPlan_Fields_} from "./BedrockDiscoveryPlan.js"
import {TreeObservationCodec} from "../../contracts/TreeObservationCodec.js"
import {TextDigest_Fields_} from "../../contracts/TextDigest.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {Exception} from "../../../haxe/Exception.js"
import {Std} from "../../../Std.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * One closed host outcome supplied to the pure Bedrock interpreter.
 */
export const BedrockDiscoveryAttempt =
Register.hxEnums()["gamecarry.minecraft.bedrock.BedrockDiscoveryAttempt"] =
{
	__ename__: "gamecarry.minecraft.bedrock.BedrockDiscoveryAttempt",
	/**
	 * Canonical evidence for the exact execution of `bedrockDiscoveryPlan()`.
	 */
	Complete: Object.assign((executionId, canonicalObservation) => ({_hx_index: 0, __enum__: "gamecarry.minecraft.bedrock.BedrockDiscoveryAttempt", "executionId": executionId, "canonicalObservation": canonicalObservation}), {_hx_name: "Complete", __params__: ["executionId", "canonicalObservation"]}),
	/**
	 * The host could not read the reviewed known-folder subtree.
	 */
	Inaccessible: {_hx_name: "Inaccessible", _hx_index: 1, __enum__: "gamecarry.minecraft.bedrock.BedrockDiscoveryAttempt"},
	/**
	 * The host cannot prove whether the bounded read completed.
	 */
	Uncertain: {_hx_name: "Uncertain", _hx_index: 2, __enum__: "gamecarry.minecraft.bedrock.BedrockDiscoveryAttempt"}
}
BedrockDiscoveryAttempt.__constructs__ = [BedrockDiscoveryAttempt.Complete, BedrockDiscoveryAttempt.Inaccessible, BedrockDiscoveryAttempt.Uncertain]
BedrockDiscoveryAttempt.__empty_constructs__ = [BedrockDiscoveryAttempt.Inaccessible, BedrockDiscoveryAttempt.Uncertain]

export const BedrockProfileKind = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockProfileKind"] =
class BedrockProfileKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockProfileKind_Impl_"
	}
	get __class__() {
		return BedrockProfileKind
	}
}


BedrockProfileKind.Shared = "shared"
BedrockProfileKind.UserProfile = "userProfile"
export const BedrockDiscoveryProblemKind = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockDiscoveryProblemKind"] =
class BedrockDiscoveryProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockDiscoveryProblemKind_Impl_"
	}
	get __class__() {
		return BedrockDiscoveryProblemKind
	}
}


BedrockDiscoveryProblemKind.Missing = "missing"
BedrockDiscoveryProblemKind.RelocatedLayout = "relocatedLayout"
BedrockDiscoveryProblemKind.Inaccessible = "inaccessible"
BedrockDiscoveryProblemKind.Uncertain = "uncertain"
BedrockDiscoveryProblemKind.MultipleCandidates = "multipleCandidates"
BedrockDiscoveryProblemKind.ObservationInvalid = "observationInvalid"
BedrockDiscoveryProblemKind.PlanInvalid = "planInvalid"
/**
 * Product discovery outcome. Every non-success state has one typed diagnostic.
 *
 * Candidate summaries are explanatory data only. A later native operation
 * must bind the original canonical evidence to a fresh approved capability.
 */
export const BedrockInstallationDiscoveryResult =
Register.hxEnums()["gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult"] =
{
	__ename__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult",
	Located: Object.assign((candidate) => ({_hx_index: 0, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "candidate": candidate}), {_hx_name: "Located", __params__: ["candidate"]}),
	Missing: Object.assign((problem) => ({_hx_index: 1, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "problem": problem}), {_hx_name: "Missing", __params__: ["problem"]}),
	Relocated: Object.assign((value) => ({_hx_index: 2, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "value": value}), {_hx_name: "Relocated", __params__: ["value"]}),
	Inaccessible: Object.assign((problem) => ({_hx_index: 3, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "problem": problem}), {_hx_name: "Inaccessible", __params__: ["problem"]}),
	Uncertain: Object.assign((problem) => ({_hx_index: 4, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "problem": problem}), {_hx_name: "Uncertain", __params__: ["problem"]}),
	Ambiguous: Object.assign((value) => ({_hx_index: 5, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "value": value}), {_hx_name: "Ambiguous", __params__: ["value"]}),
	Rejected: Object.assign((problem) => ({_hx_index: 6, __enum__: "gamecarry.minecraft.bedrock.BedrockInstallationDiscoveryResult", "problem": problem}), {_hx_name: "Rejected", __params__: ["problem"]})
}
BedrockInstallationDiscoveryResult.__constructs__ = [BedrockInstallationDiscoveryResult.Located, BedrockInstallationDiscoveryResult.Missing, BedrockInstallationDiscoveryResult.Relocated, BedrockInstallationDiscoveryResult.Inaccessible, BedrockInstallationDiscoveryResult.Uncertain, BedrockInstallationDiscoveryResult.Ambiguous, BedrockInstallationDiscoveryResult.Rejected]
BedrockInstallationDiscoveryResult.__empty_constructs__ = []

export const BedrockInstallationDiscovery_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockInstallationDiscovery_Fields_"] =
class BedrockInstallationDiscovery_Fields_ {

	/**
	 * Interprets one bounded host attempt without performing an effect.
	 */
	static discoverBedrockInstallation(attempt) {
		switch (attempt._hx_index) {
			case 0:
				const executionId = attempt.executionId;
				const canonicalObservation = attempt.canonicalObservation;
				return BedrockInstallationDiscovery_Fields_.discoverComplete(executionId, canonicalObservation);
				break
			case 1:
				return BedrockInstallationDiscoveryResult.Inaccessible(BedrockInstallationDiscovery_Fields_.problem("inaccessible"));
				break
			case 2:
				return BedrockInstallationDiscoveryResult.Uncertain(BedrockInstallationDiscovery_Fields_.problem("uncertain"));
				break
		};
	}
	static discoverComplete(executionId, canonicalObservation) {
		let planned;
		const _g = BedrockDiscoveryPlan_Fields_.bedrockDiscoveryPlan();
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				planned = value;
				break
			case 1:
				const _g1 = _g.problem;
				return BedrockInstallationDiscoveryResult.Rejected(BedrockInstallationDiscovery_Fields_.problem("planInvalid"));
				break
		};
		let stored;
		const _g2 = TreeObservationCodec.decodeForPlannedExecution(canonicalObservation, planned, executionId);
		switch (_g2._hx_index) {
			case 0:
				const value1 = _g2.value;
				stored = value1;
				break
			case 1:
				const error = _g2.error;
				return BedrockInstallationDiscoveryResult.Rejected(BedrockInstallationDiscovery_Fields_.problem("observationInvalid", 0, error.code, error.path));
				break
		};
		const inventory = BedrockInstallationDiscovery_Fields_.inventory(stored);
		if (inventory.malformedTerminal) {
			return BedrockInstallationDiscoveryResult.Rejected(BedrockInstallationDiscovery_Fields_.problem("observationInvalid"));
		};
		const all = inventory.supported.concat(inventory.relocated);
		if (all.length > 1) {
			return BedrockInstallationDiscoveryResult.Ambiguous(BedrockInstallationDiscovery_Fields_.candidateProblem(all, BedrockInstallationDiscovery_Fields_.problem("multipleCandidates", all.length)));
		};
		if (inventory.supported.length == 1) {
			return BedrockInstallationDiscoveryResult.Located(inventory.supported[0]);
		};
		if (inventory.relocated.length == 1) {
			return BedrockInstallationDiscoveryResult.Relocated(BedrockInstallationDiscovery_Fields_.candidateProblem(inventory.relocated, BedrockInstallationDiscovery_Fields_.problem("relocatedLayout", 1)));
		};
		return BedrockInstallationDiscoveryResult.Missing(BedrockInstallationDiscovery_Fields_.problem("missing"));
	}
	static inventory(stored) {
		const supported = [];
		const relocated = [];
		let malformedTerminal = false;
		let _g = 0;
		const _g1 = stored.observation.entries;
		while (_g < _g1.length) {
			const entry = _g1[_g];
			++_g;
			switch (entry._hx_index) {
				case 0:
					const path = entry.path;
					if (BedrockInstallationDiscovery_Fields_.lastHex(path) != BedrockInstallationDiscovery_Fields_.COM_MOJANG) {
						continue;
					};
					const candidate = BedrockInstallationDiscovery_Fields_.candidateFor(path);
					if (BedrockInstallationDiscovery_Fields_.isSupportedPath(path)) {
						supported.push(candidate);
					} else {
						relocated.push(candidate);
					};
					break
				case 1:
					const _g2 = entry.sizeBytes;
					const path1 = entry.path;
					if (BedrockInstallationDiscovery_Fields_.lastHex(path1) == BedrockInstallationDiscovery_Fields_.COM_MOJANG) {
						malformedTerminal = true;
					};
					break
			};
		};
		return {"supported": supported, "relocated": relocated, "malformedTerminal": malformedTerminal};
	}
	static isSupportedPath(path) {
		if (path.segments.length == 4 && path.segments[0] == BedrockInstallationDiscovery_Fields_.USERS && path.segments[2] == BedrockInstallationDiscovery_Fields_.GAMES) {
			return path.segments[3] == BedrockInstallationDiscovery_Fields_.COM_MOJANG;
		} else {
			return false;
		};
	}
	static candidateFor(path) {
		const _g = [];
		let _g1 = 0;
		const _g2 = path.segments;
		while (_g1 < _g2.length) {
			const segment = _g2[_g1];
			++_g1;
			_g.push(segment);
		};
		const exact = _g.join("/");
		const profileKind = (path.segments.length > 1 && path.segments[1] == BedrockInstallationDiscovery_Fields_.SHARED) ? "shared" : "userProfile";
		return {"candidateId": "sha256:" + TextDigest_Fields_.sha256Hex("gamecarry.minecraft-bedrock.installation@1\n" + exact), "profileKind": profileKind};
	}
	static lastHex(path) {
		if (path.segments.length == 0) {
			return "";
		} else {
			return path.segments[path.segments.length - 1];
		};
	}
	static candidateProblem(values, diagnostic) {
		return {"candidates": values.slice(), "problem": diagnostic};
	}
	static problem(kind, candidateCount, contractCode, contractPath) {
		if (candidateCount == null) {
			candidateCount = 0;
		};
		const tmp = "minecraft.bedrock.discovery." + kind;
		let tmp1;
		switch (kind) {
			case "inaccessible":
				tmp1 = "The host could not read the bounded Bedrock users subtree.";
				break
			case "missing":
				tmp1 = "No current Windows Bedrock installation was found in the documented users layout.";
				break
			case "multipleCandidates":
				tmp1 = "More than one possible Bedrock installation was found; GameCarry will not guess.";
				break
			case "observationInvalid":
				tmp1 = "The discovery observation failed strict validation.";
				break
			case "planInvalid":
				tmp1 = "The built-in Bedrock discovery plan failed strict validation.";
				break
			case "relocatedLayout":
				tmp1 = "A com.mojang directory exists outside the documented current layout.";
				break
			case "uncertain":
				tmp1 = "The host cannot prove that Bedrock discovery completed.";
				break
		};
		return {"kind": kind, "code": tmp, "message": tmp1, "candidateCount": candidateCount, "contractCode": contractCode, "contractPath": contractPath};
	}
	static asciiHex(value) {
		let result_b = "";
		const hex = "0123456789abcdef";
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code > 127) {
				throw Exception.thrown("The built-in Bedrock path must use ASCII.");
			};
			result_b += Std.string(hex.charAt(code >> 4));
			result_b += Std.string(hex.charAt(code & 15));
		};
		return result_b;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockInstallationDiscovery.BedrockInstallationDiscovery_Fields_"
	}
	get __class__() {
		return BedrockInstallationDiscovery_Fields_
	}
}


BedrockInstallationDiscovery_Fields_.USERS = BedrockInstallationDiscovery_Fields_.asciiHex("users")
BedrockInstallationDiscovery_Fields_.GAMES = BedrockInstallationDiscovery_Fields_.asciiHex("games")
BedrockInstallationDiscovery_Fields_.COM_MOJANG = BedrockInstallationDiscovery_Fields_.asciiHex(BedrockDataFolder_Fields_.BEDROCK_DATA_FOLDER)
BedrockInstallationDiscovery_Fields_.SHARED = BedrockInstallationDiscovery_Fields_.asciiHex("shared")
export const discoverBedrockInstallation = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation

//# sourceMappingURL=BedrockInstallationDiscovery.js.map
