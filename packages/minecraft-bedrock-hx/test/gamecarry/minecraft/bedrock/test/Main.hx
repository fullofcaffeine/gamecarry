package gamecarry.minecraft.bedrock.test;

import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.minecraft.bedrock.BedrockDiscoveryPlan.bedrockDiscoveryPlan;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockDiscoveryAttempt;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockDiscoveryProblemKind;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockInstallationDiscoveryResult;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockProfileKind;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.discoverBedrockInstallation;

private typedef EntryWire = {
  final kind:String;
  final pathSegments:Array<String>;
  final ?sizeBytes:String;
}

class Main {
  static function main():Void {
    final planned = requirePlan();
    verifyPlan(planned);
    verifyLocated(planned);
    verifyMissing(planned);
    verifyRelocated(planned);
    verifyInaccessibleAndUncertain();
    verifyMultiple(planned);
    verifyInvalid(planned);
    trace("Verified bounded current Windows Bedrock installation discovery.");
  }

  static function verifyPlan(planned:PlannedDiscoveryV1):Void {
    final first = PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan);
    final second = PluginAuthorityPlanCodec.encodeBackupPlan(requirePlan().authorityPlan.plan);
    assert(first == second, "the built-in plan must compile deterministically");
    assert(first.indexOf('"catalogId":"roamingAppData"') >= 0
      && first.indexOf('"below":"Minecraft Bedrock"') >= 0,
      "the plan must resolve the reviewed Windows known folder instead of an environment string");
    assert(first.indexOf("users/**") >= 0,
      "the plan must enumerate only the documented Bedrock users family");
    assert(first.indexOf('"maxDepth":4') >= 0,
      "installation discovery must stop at the com.mojang root");
    for (forbidden in ["%APPDATA%", "C:\\\\", "/Users/", "nativePath", "HOME"])
      assert(first.indexOf(forbidden) < 0,
        'the plan leaked host-specific text "$forbidden"');
  }

  static function verifyLocated(planned:PlannedDiscoveryV1):Void {
    final entries = candidateEntries("profile-a");
    final first = discoverBedrockInstallation(Complete("bedrock-located", observation(
      planned, "bedrock-located", entries)));
    final second = discoverBedrockInstallation(Complete("bedrock-located", observation(
      planned, "bedrock-located", entries)));
    final firstId = switch first {
      case Located(candidate):
        assert(candidate.profileKind == BedrockProfileKind.UserProfile,
          "a non-shared user directory must remain a user-profile candidate");
        candidate.candidateId;
      default: fail("the documented user profile was not located");
    };
    final secondId = switch second {
      case Located(candidate): candidate.candidateId;
      default: fail("the repeated documented user profile was not located");
    };
    assert(firstId == secondId && StringTools.startsWith(firstId, "sha256:"),
      "the same canonical evidence must produce one deterministic redacted candidate ID");
    assert(firstId.indexOf("profile-a") < 0,
      "candidate identity must not expose the user-directory name");

    switch discoverBedrockInstallation(Complete("bedrock-shared", observation(
        planned, "bedrock-shared", candidateEntries("shared")))) {
      case Located(candidate):
        assert(candidate.profileKind == BedrockProfileKind.Shared,
          "the documented shared profile must be identified without hard-coding it as the only profile");
      default: fail("the documented shared candidate was not located");
    }
  }

  static function verifyMissing(planned:PlannedDiscoveryV1):Void
    switch discoverBedrockInstallation(Complete("bedrock-missing", observation(
        planned, "bedrock-missing", []))) {
      case Missing(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Missing
          && problem.candidateCount == 0,
          "a complete empty observation must report typed missing evidence");
      default: fail("a complete empty observation did not report missing");
    }

  static function verifyRelocated(planned:PlannedDiscoveryV1):Void {
    final entries = directories([
      ["users"],
      ["users", "profile-a"],
      ["users", "profile-a", "com.mojang"]
    ]);
    switch discoverBedrockInstallation(Complete("bedrock-relocated", observation(
        planned, "bedrock-relocated", entries))) {
      case Relocated(value):
        assert(value.problem.kind == BedrockDiscoveryProblemKind.RelocatedLayout
          && value.problem.candidateCount == 1 && value.candidates.length == 1,
          "an off-layout com.mojang directory must be reported without guessing a root");
      default: fail("an off-layout com.mojang directory was not reported as relocated");
    }
  }

  static function verifyInaccessibleAndUncertain():Void {
    switch discoverBedrockInstallation(BedrockDiscoveryAttempt.Inaccessible) {
      case Inaccessible(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Inaccessible,
          "an inaccessible root must retain its typed state");
      default: fail("an inaccessible root became another result");
    }
    switch discoverBedrockInstallation(BedrockDiscoveryAttempt.Uncertain) {
      case Uncertain(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Uncertain,
          "an incomplete host attempt must remain uncertain");
      default: fail("an uncertain host attempt became another result");
    }
  }

  static function verifyMultiple(planned:PlannedDiscoveryV1):Void {
    final entries = candidateEntries("profile-a").concat(candidateEntries("shared").slice(1));
    switch discoverBedrockInstallation(Complete("bedrock-multiple", observation(
        planned, "bedrock-multiple", entries))) {
      case Ambiguous(value):
        assert(value.problem.kind == BedrockDiscoveryProblemKind.MultipleCandidates
          && value.problem.candidateCount == 2 && value.candidates.length == 2,
          "two supported roots must produce one explicit ambiguity");
        assert(value.candidates[0].candidateId != value.candidates[1].candidateId,
          "ambiguous roots need distinct redacted evidence identities");
      case Rejected(problem):
        fail('multiple-root evidence was rejected: ${problem.contractCode} at ${problem.contractPath}');
      case Located(_): fail("multiple roots produced one located result");
      case Missing(problem): fail('multiple roots became missing: ${problem.code}');
      case Relocated(value): fail('multiple roots became relocated: ${value.problem.code}');
      case Inaccessible(problem): fail('multiple roots became inaccessible: ${problem.code}');
      case Uncertain(problem): fail('multiple roots became uncertain: ${problem.code}');
    }
  }

  static function verifyInvalid(planned:PlannedDiscoveryV1):Void {
    final wrongDigest = StringTools.replace(
      observation(planned, "bedrock-wrong-digest", candidateEntries("profile-a")),
      planned.authorityPlan.planDigest.value(),
      "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    );
    switch discoverBedrockInstallation(Complete("bedrock-wrong-digest", wrongDigest)) {
      case Rejected(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.ObservationInvalid
          && problem.contractCode != null && problem.contractPath != null,
          "a mismatched observation must retain the closed contract diagnostic");
      default: fail("a mismatched observation was accepted");
    }

    final terminalFile = candidateEntries("profile-a");
    terminalFile[terminalFile.length - 1] = {
      kind: "regularFile",
      pathSegments: terminalFile[terminalFile.length - 1].pathSegments.copy(),
      sizeBytes: "0"
    };
    switch discoverBedrockInstallation(Complete("bedrock-terminal-file", observation(
        planned, "bedrock-terminal-file", terminalFile))) {
      case Rejected(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.ObservationInvalid,
          "a file named com.mojang must not become an installation root");
      default: fail("a file named com.mojang was accepted as an installation");
    }
  }

  static function candidateEntries(userDirectory:String):Array<EntryWire>
    return directories([
      ["users"],
      ["users", userDirectory],
      ["users", userDirectory, "games"],
      ["users", userDirectory, "games", "com.mojang"]
    ]);

  static function directories(paths:Array<Array<String>>):Array<EntryWire>
    return paths.map(path -> ({kind: "directory", pathSegments: path.map(asciiHex)} : EntryWire));

  static function observation(planned:PlannedDiscoveryV1, executionId:String,
      entries:Array<EntryWire>):String {
    final effect = switch planned.authorityPlan.plan.effects[0] {
      case EnumerateTree(value): value;
      default: return fail("the built-in plan did not contain its enumerate-tree effect");
    };
    return haxe.Json.stringify({
      formatVersion: "gamecarry.tree-observation@1",
      plugin: {
        id: planned.authorityPlan.plan.plugin.id,
        version: planned.authorityPlan.plan.plugin.version
      },
      platform: planned.authorityPlan.plan.platform.value(),
      definitionDigest: planned.definition.definitionDigest.value(),
      authorityPlanDigest: planned.authorityPlan.planDigest.value(),
      executionId: executionId,
      requirementId: effect.requirementId.value(),
      effectId: effect.effectId.value(),
      rootId: effect.rootId.value(),
      pathPolicy: "portableAsciiExact@1",
      completion: "complete",
      entries: entries,
      entryCount: entries.length,
      totalFileBytes: "0"
    });
  }

  static function requirePlan():PlannedDiscoveryV1
    return switch bedrockDiscoveryPlan() {
      case Planned(value): value;
      case Rejected(problem): fail('the built-in plan was rejected at ${problem.sourcePath}');
    }

  static function asciiHex(value:String):String {
    final output = new StringBuf();
    final hex = "0123456789abcdef";
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code > 0x7f)
        return fail("the virtual path fixture must use ASCII");
      output.add(hex.charAt(code >> 4));
      output.add(hex.charAt(code & 0x0f));
    }
    return output.toString();
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}
