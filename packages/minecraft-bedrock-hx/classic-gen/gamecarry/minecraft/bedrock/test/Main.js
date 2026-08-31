import {BedrockArtifactInventory_Fields_} from "../BedrockArtifactInventory.js"
import {Std} from "../../../../Std.js"
import {Bytes} from "../../../../haxe/io/Bytes.js"
import {Resource} from "../../../../haxe/Resource.js"
import {Base64} from "../../../../haxe/crypto/Base64.js"
import {PluginAuthorityPlanCodec} from "../../../contracts/PluginAuthorityPlanCodec.js"
import {BedrockInstallationDiscovery_Fields_, BedrockDiscoveryAttempt} from "../BedrockInstallationDiscovery.js"
import {StringTools} from "../../../../StringTools.js"
import {BedrockDiscoveryPlan_Fields_} from "../BedrockDiscoveryPlan.js"
import {HxOverrides} from "../../../../HxOverrides.js"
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
		Main.verifySyntheticInventoryCorpus();
		Main.verifyInventoryPolicyControls();
		console.log("test/gamecarry/minecraft/bedrock/test/Main.hx:60:","Verified bounded current Windows Bedrock installation discovery.");
	}
	static verifyInventoryPolicyControls() {
		const result = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("development_behavior_packs/dev/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Dev behavior\",\"description\":\"Invented\",\"uuid\":\"77777777-7777-4777-8777-777777777777\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"data\",\"uuid\":\"77777777-7777-4777-8777-777777777778\",\"version\":[1,0,0]}]}"), Main.inventoryEntry("development_resource_packs/dev/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Dev resources\",\"description\":\"Invented\",\"uuid\":\"88888888-8888-4888-8888-888888888888\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"resources\",\"uuid\":\"88888888-8888-4888-8888-888888888889\",\"version\":[1,0,0]}]}"), Main.inventoryEntry("marketplace/owned/content.bin", "protected"), Main.inventoryEntry("minecraftWorlds/dev/cache/transient.bin", "cache"), Main.inventoryEntry("minecraftWorlds/dev/logs/session.txt", "log"), Main.inventoryEntry("minecraftWorlds/dev/native/helper.dll", "binary"), Main.inventoryEntry("mystery/new-format.bin", "unknown")]);
		Main.assert(result.inventory.length == 2 && Std.string(result.inventory[0].kind) == "developmentBehaviorPack" && Std.string(result.inventory[1].kind) == "developmentResourcePack" && Std.string(result.inventory[0].status) == "supported" && Std.string(result.inventory[1].status) == "supported", "the two reviewed development-pack roots must remain explicit artifact families");
		Main.assert(result.excluded.length == 4 && Std.string(result.excluded[0].reason) == "protectedOrAccountContent" && Std.string(result.excluded[1].reason) == "cache" && Std.string(result.excluded[2].reason) == "log" && Std.string(result.excluded[3].reason) == "binary", "protected content, nested caches and logs, and binaries must remain excluded by product policy");
		Main.assert(result.unknown.length == 1 && result.unknown[0].path == "mystery/new-format.bin", "an unfamiliar root must remain visible and must not become an artifact");
		Main.assertInventoryRejected([Main.inventoryEntry("../outside", "bad")], "a traversal-shaped logical path must fail before classification");
		const path = "minecraftWorlds/CON/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path, "bad")], "" + path + " must fail the shared portable-path boundary");
		const path1 = "minecraftWorlds/world?/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path1, "bad")], "" + path1 + " must fail the shared portable-path boundary");
		const path2 = "minecraftWorlds/name./level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path2, "bad")], "" + path2 + " must fail the shared portable-path boundary");
		const path3 = "minecraftWorlds/Café/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path3, "bad")], "" + path3 + " must fail the shared portable-path boundary");
		const path4 = "minecraftWorlds/" + String.fromCodePoint(55296) + "/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path4, "bad")], "" + path4 + " must fail the shared portable-path boundary");
		Main.assertInventoryRejected([Main.inventoryEntry("unknown/same", "one"), Main.inventoryEntry("unknown/same", "two")], "duplicate observed paths must fail before classification");
		Main.assertInventoryRejected([{"path": "unknown/too-large", "sizeBytes": "18446744073709551616", "contentUtf8": null}], "a byte size above UInt64 must fail before classification");
		const nestedWorld = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("minecraftWorlds/spoof/nested/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/spoof/nested/db/chunk", "chunk")]);
		Main.assert(nestedWorld.inventory.length == 1 && Std.string(nestedWorld.inventory[0].status) == "partial", "nested world markers must not make the artifact root complete");
		const nestedPack = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("behavior_packs/spoof/nested/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Nested\",\"description\":\"Invented\",\"uuid\":\"99999999-9999-4999-8999-999999999999\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"data\",\"uuid\":\"99999999-9999-4999-8999-999999999998\",\"version\":[1,0,0]}]}")]);
		Main.assert(nestedPack.inventory.length == 1 && Std.string(nestedPack.inventory[0].status) == "malformed", "a nested manifest must not provide pack-root identity");
	}
	static inventoryEntry(path, content) {
		return {"path": path, "sizeBytes": Std.string(Bytes.ofString(content).length), "contentUtf8": content};
	}
	static assertInventoryRejected(entries, message) {
		let rejected = false;
		try {
			BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(entries);
		}catch (_g) {
			rejected = true;
		};
		Main.assert(rejected, message);
	}
	static verifySyntheticInventoryCorpus() {
		const source = Resource.getString("minecraft-bedrock-synthetic-corpus");
		if (source == null) {
			Main.fail("the synthetic inventory corpus resource is missing");
		};
		const corpus = JSON.parse(source);
		let _g = 0;
		const _g1 = corpus.cases;
		while (_g < _g1.length) {
			const fixture = _g1[_g];
			++_g;
			const entries = [];
			let _g2 = 0;
			const _g3 = fixture.entries;
			while (_g2 < _g3.length) {
				const entry = _g3[_g2];
				++_g2;
				if (entry.kind == "directory") {
					continue;
				};
				const bytes = (entry.contentUtf8 != null) ? Bytes.ofString(entry.contentUtf8) : (entry.contentBase64 != null) ? Base64.decode(entry.contentBase64) : Main.fail("fixture " + fixture.id + " has a file without content");
				entries.push({"path": entry.path, "sizeBytes": (bytes.length == null) ? "null" : "" + bytes.length, "contentUtf8": entry.contentUtf8});
			};
			Main.assertInventory(fixture.id, BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(entries), fixture.expected);
		};
	}
	static assertInventory(caseId, actual, expected) {
		Main.assert(actual.inventory.length == expected.inventory.length, "" + caseId + " inventory count changed");
		let _g = 0;
		const _g1 = expected.inventory.length;
		while (_g < _g1) {
			const index = _g++;
			const left = actual.inventory[index];
			const right = expected.inventory[index];
			Main.assert(left.id == right.id && Std.string(left.kind) == right.kind && Std.string(left.portability) == right.portability && Std.string(left.status) == right.status && left.sizeBytes == right.sizeBytes, "" + caseId + " inventory[" + index + "] classification changed");
			Main.assert(left.evidencePaths.join("\n") == right.evidencePaths.join("\n"), "" + caseId + " inventory[" + index + "] evidence changed");
			if (right.identity == null) {
				Main.assert(left.identity == null, "" + caseId + " inventory[" + index + "] invented an identity");
			} else {
				Main.assert(left.identity != null && left.identity.uuid == right.identity.uuid && left.identity.version.join(".") == right.identity.version.join("."), "" + caseId + " inventory[" + index + "] identity changed");
			};
		};
		const excluded = (expected.excluded == null) ? [] : expected.excluded;
		Main.assert(actual.excluded.length == excluded.length, "" + caseId + " exclusion count changed");
		let _g2 = 0;
		const _g3 = excluded.length;
		while (_g2 < _g3) {
			const index = _g2++;
			Main.assert(actual.excluded[index].path == excluded[index].path && Std.string(actual.excluded[index].reason) == excluded[index].reason, "" + caseId + " exclusion[" + index + "] changed");
		};
		const unknown = (expected.unknown == null) ? [] : expected.unknown;
		Main.assert(actual.unknown.length == unknown.length, "" + caseId + " unknown count changed");
		let _g4 = 0;
		const _g5 = unknown.length;
		while (_g4 < _g5) {
			const index = _g4++;
			Main.assert(actual.unknown[index].path == unknown[index].path && actual.unknown[index].reason == unknown[index].reason, "" + caseId + " unknown[" + index + "] changed");
		};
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