import {PluginAuthorityPlanCodec} from "../../../contracts/PluginAuthorityPlanCodec.js"
import {BedrockInstallationDiscovery_Fields_, BedrockDiscoveryAttempt} from "../BedrockInstallationDiscovery.js"
import {StringTools} from "../../../../StringTools.js"
import {BedrockDiscoveryPlan_Fields_} from "../BedrockDiscoveryPlan.js"
import {HxOverrides} from "../../../../HxOverrides.js"
import {Std} from "../../../../Std.js"
import {Exception} from "../../../../haxe/Exception.js"
import {Register} from "../../../../genes/Register.js"

const $global = Register.$global

export const Main = Register.hxClasses()["gamecarry.minecraft.bedrock.test.Main"] =
class Main {
	static main() {
		const planned = Main.requirePlan();
		Main.verifyPlan(planned);
		Main.verifyLocated(planned);
		Main.verifyMissing(planned);
		Main.verifyRelocated(planned);
		Main.verifyInaccessibleAndUncertain();
		Main.verifyMultiple(planned);
		Main.verifyInvalid(planned);
		console.log("test/gamecarry/minecraft/bedrock/test/Main.hx:30:","Verified bounded current Windows Bedrock installation discovery.");
	}
	static verifyPlan(planned) {
		const first = PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan);
		const second = PluginAuthorityPlanCodec.encodeBackupPlan(Main.requirePlan().authorityPlan.plan);
		Main.assert(first == second, "the built-in plan must compile deterministically");
		Main.assert(first.indexOf("\"catalogId\":\"roamingAppData\"") >= 0 && first.indexOf("\"below\":\"Minecraft Bedrock\"") >= 0, "the plan must resolve the reviewed Windows known folder instead of an environment string");
		Main.assert(first.indexOf("users/**") >= 0, "the plan must enumerate only the documented Bedrock users family");
		Main.assert(first.indexOf("\"maxDepth\":4") >= 0, "installation discovery must stop at the com.mojang root");
		const forbidden = "%APPDATA%";
		Main.assert(first.indexOf(forbidden) < 0, "the plan leaked host-specific text \"" + forbidden + "\"");
		const forbidden1 = "C:\\\\";
		Main.assert(first.indexOf(forbidden1) < 0, "the plan leaked host-specific text \"" + forbidden1 + "\"");
		const forbidden2 = "/Users/";
		Main.assert(first.indexOf(forbidden2) < 0, "the plan leaked host-specific text \"" + forbidden2 + "\"");
		const forbidden3 = "nativePath";
		Main.assert(first.indexOf(forbidden3) < 0, "the plan leaked host-specific text \"" + forbidden3 + "\"");
		const forbidden4 = "HOME";
		Main.assert(first.indexOf(forbidden4) < 0, "the plan leaked host-specific text \"" + forbidden4 + "\"");
	}
	static verifyLocated(planned) {
		const entries = Main.candidateEntries("profile-a");
		const first = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-located", Main.observation(planned, "bedrock-located", entries)));
		const second = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-located", Main.observation(planned, "bedrock-located", entries)));
		let firstId;
		if (first._hx_index == 0) {
			const candidate = first.candidate;
			Main.assert(candidate.profileKind == "userProfile", "a non-shared user directory must remain a user-profile candidate");
			firstId = candidate.candidateId;
		} else {
			firstId = Main.fail("the documented user profile was not located");
		};
		let secondId;
		if (second._hx_index == 0) {
			const candidate = second.candidate;
			secondId = candidate.candidateId;
		} else {
			secondId = Main.fail("the repeated documented user profile was not located");
		};
		Main.assert(firstId == secondId && firstId.startsWith("sha256:"), "the same canonical evidence must produce one deterministic redacted candidate ID");
		Main.assert(firstId.indexOf("profile-a") < 0, "candidate identity must not expose the user-directory name");
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-shared", Main.observation(planned, "bedrock-shared", Main.candidateEntries("shared"))));
		if (_g._hx_index == 0) {
			const candidate = _g.candidate;
			Main.assert(candidate.profileKind == "shared", "the documented shared profile must be identified without hard-coding it as the only profile");
		} else {
			Main.fail("the documented shared candidate was not located");
		};
	}
	static verifyMissing(planned) {
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-missing", Main.observation(planned, "bedrock-missing", [])));
		if (_g._hx_index == 1) {
			const problem = _g.problem;
			Main.assert(problem.kind == "missing" && problem.candidateCount == 0, "a complete empty observation must report typed missing evidence");
		} else {
			Main.fail("a complete empty observation did not report missing");
		};
	}
	static verifyRelocated(planned) {
		const entries = Main.directories([["users"], ["users", "profile-a"], ["users", "profile-a", "com.mojang"]]);
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-relocated", Main.observation(planned, "bedrock-relocated", entries)));
		if (_g._hx_index == 2) {
			const value = _g.value;
			Main.assert(value.problem.kind == "relocatedLayout" && value.problem.candidateCount == 1 && value.candidates.length == 1, "an off-layout com.mojang directory must be reported without guessing a root");
		} else {
			Main.fail("an off-layout com.mojang directory was not reported as relocated");
		};
	}
	static verifyInaccessibleAndUncertain() {
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Inaccessible);
		if (_g._hx_index == 3) {
			const problem = _g.problem;
			Main.assert(problem.kind == "inaccessible", "an inaccessible root must retain its typed state");
		} else {
			Main.fail("an inaccessible root became another result");
		};
		const _g1 = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Uncertain);
		if (_g1._hx_index == 4) {
			const problem = _g1.problem;
			Main.assert(problem.kind == "uncertain", "an incomplete host attempt must remain uncertain");
		} else {
			Main.fail("an uncertain host attempt became another result");
		};
	}
	static verifyMultiple(planned) {
		const entries = Main.candidateEntries("profile-a").concat(Main.candidateEntries("shared").slice(1));
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-multiple", Main.observation(planned, "bedrock-multiple", entries)));
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.candidate;
				Main.fail("multiple roots produced one located result");
				break
			case 1:
				const problem = _g.problem;
				Main.fail("multiple roots became missing: " + problem.code);
				break
			case 2:
				const value = _g.value;
				Main.fail("multiple roots became relocated: " + value.problem.code);
				break
			case 3:
				const problem1 = _g.problem;
				Main.fail("multiple roots became inaccessible: " + problem1.code);
				break
			case 4:
				const problem2 = _g.problem;
				Main.fail("multiple roots became uncertain: " + problem2.code);
				break
			case 5:
				const value1 = _g.value;
				Main.assert(value1.problem.kind == "multipleCandidates" && value1.problem.candidateCount == 2 && value1.candidates.length == 2, "two supported roots must produce one explicit ambiguity");
				Main.assert(value1.candidates[0].candidateId != value1.candidates[1].candidateId, "ambiguous roots need distinct redacted evidence identities");
				break
			case 6:
				const problem3 = _g.problem;
				Main.fail("multiple-root evidence was rejected: " + problem3.contractCode + " at " + problem3.contractPath);
				break
		};
	}
	static verifyInvalid(planned) {
		const wrongDigest = StringTools.replace(Main.observation(planned, "bedrock-wrong-digest", Main.candidateEntries("profile-a")), planned.authorityPlan.planDigest, "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-wrong-digest", wrongDigest));
		if (_g._hx_index == 6) {
			const problem = _g.problem;
			Main.assert(problem.kind == "observationInvalid" && problem.contractCode != null && problem.contractPath != null, "a mismatched observation must retain the closed contract diagnostic");
		} else {
			Main.fail("a mismatched observation was accepted");
		};
		const terminalFile = Main.candidateEntries("profile-a");
		terminalFile[terminalFile.length - 1] = {"kind": "regularFile", "pathSegments": terminalFile[terminalFile.length - 1].pathSegments.slice(), "sizeBytes": "0"};
		const _g1 = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-terminal-file", Main.observation(planned, "bedrock-terminal-file", terminalFile)));
		if (_g1._hx_index == 6) {
			const problem = _g1.problem;
			Main.assert(problem.kind == "observationInvalid", "a file named com.mojang must not become an installation root");
		} else {
			Main.fail("a file named com.mojang was accepted as an installation");
		};
	}
	static candidateEntries(userDirectory) {
		return Main.directories([["users"], ["users", userDirectory], ["users", userDirectory, "games"], ["users", userDirectory, "games", "com.mojang"]]);
	}
	static directories(paths) {
		const result = new Array(paths.length);
		let _g = 0;
		const _g1 = paths.length;
		while (_g < _g1) {
			const i = _g++;
			const path = paths[i];
			const f = Main.asciiHex;
			const result1 = new Array(path.length);
			let _g1 = 0;
			const _g2 = path.length;
			while (_g1 < _g2) {
				const i = _g1++;
				result1[i] = f(path[i]);
			};
			result[i] = {"kind": "directory", "pathSegments": result1};
		};
		return result;
	}
	static observation(planned, executionId, entries) {
		let effect;
		const _g = planned.authorityPlan.plan.effects[0];
		if (_g._hx_index == 0) {
			const value = _g.value;
			effect = value;
		} else {
			return Main.fail("the built-in plan did not contain its enumerate-tree effect");
		};
		return JSON.stringify({"formatVersion": "gamecarry.tree-observation@1", "plugin": {"id": planned.authorityPlan.plan.plugin.id, "version": planned.authorityPlan.plan.plugin.version}, "platform": planned.authorityPlan.plan.platform, "definitionDigest": planned.definition.definitionDigest, "authorityPlanDigest": planned.authorityPlan.planDigest, "executionId": executionId, "requirementId": effect.requirementId, "effectId": effect.effectId, "rootId": effect.rootId, "pathPolicy": "portableAsciiExact@1", "completion": "complete", "entries": entries, "entryCount": entries.length, "totalFileBytes": "0"});
	}
	static requirePlan() {
		const _g = BedrockDiscoveryPlan_Fields_.bedrockDiscoveryPlan();
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				return value;
				break
			case 1:
				const problem = _g.problem;
				return Main.fail("the built-in plan was rejected at " + problem.sourcePath);
				break
		};
	}
	static asciiHex(value) {
		let output_b = "";
		const hex = "0123456789abcdef";
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code > 127) {
				return Main.fail("the virtual path fixture must use ASCII");
			};
			output_b += Std.string(hex.charAt(code >> 4));
			output_b += Std.string(hex.charAt(code & 15));
		};
		return output_b;
	}
	static assert(condition, message) {
		if (!condition) {
			Main.fail(message);
		};
	}
	static fail(message) {
		throw Exception.thrown(message);
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.test.Main"
	}
	get __class__() {
		return Main
	}
}

//# sourceMappingURL=Main.js.map