package gamecarry.minecraft.bedrock;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.TreeObservation.ObservedRelativePath;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservation.TreeObservationEntryV1;
import gamecarry.contracts.TreeObservationCodec;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.minecraft.bedrock.BedrockDataFolder.BEDROCK_DATA_FOLDER;
import gamecarry.minecraft.bedrock.BedrockDiscoveryPlan.bedrockDiscoveryPlan;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.ds.ReadOnlyArray;

/** One closed host outcome supplied to the pure Bedrock interpreter. */
enum BedrockDiscoveryAttempt {
  /** Canonical evidence for the exact execution of `bedrockDiscoveryPlan()`. */
  Complete(executionId:String, canonicalObservation:String);
  /** The host could not read the reviewed known-folder subtree. */
  Inaccessible;
  /** The host cannot prove whether the bounded read completed. */
  Uncertain;
}

@:ts.type('"shared" | "userProfile"')
enum abstract BedrockProfileKind(String) {
  final Shared = "shared";
  final UserProfile = "userProfile";

  public inline function value():String
    return this;
}

/**
 * Safe summary of one supported installation root.
 *
 * `candidateId` is a digest of the exact relative path evidence. It is not a
 * path or capability and cannot be used to access the host filesystem.
 */
@:ts.type("Readonly<{ candidateId: string; profileKind: 'shared' | 'userProfile' }>")
typedef BedrockInstallationCandidate = {
  final candidateId:String;
  final profileKind:BedrockProfileKind;
}

@:ts.type('"missing" | "relocatedLayout" | "inaccessible" | "uncertain" | "multipleCandidates" | "observationInvalid" | "planInvalid"')
enum abstract BedrockDiscoveryProblemKind(String) {
  final Missing = "missing";
  final RelocatedLayout = "relocatedLayout";
  final Inaccessible = "inaccessible";
  final Uncertain = "uncertain";
  final MultipleCandidates = "multipleCandidates";
  final ObservationInvalid = "observationInvalid";
  final PlanInvalid = "planInvalid";

  public inline function value():String
    return this;
}

/** Redacted diagnostic. It cannot contain a native path or host error. */
@:ts.type("Readonly<{ kind: 'missing' | 'relocatedLayout' | 'inaccessible' | 'uncertain' | 'multipleCandidates' | 'observationInvalid' | 'planInvalid'; code: string; message: string; candidateCount: number; contractCode: string | null; contractPath: string | null }>")
typedef BedrockDiscoveryProblem = {
  final kind:BedrockDiscoveryProblemKind;
  final code:String;
  final message:String;
  final candidateCount:Int;
  final contractCode:Null<String>;
  final contractPath:Null<String>;
}

/** Readonly explanatory candidates paired with their exact diagnostic. */
@:ts.type("Readonly<{ candidates: readonly BedrockInstallationCandidate[]; problem: BedrockDiscoveryProblem }>")
typedef BedrockCandidateProblem = {
  @:ts.type("readonly BedrockInstallationCandidate[]")
  final candidates:ReadOnlyArray<BedrockInstallationCandidate>;
  final problem:BedrockDiscoveryProblem;
}

/**
 * Product discovery outcome. Every non-success state has one typed diagnostic.
 *
 * Candidate summaries are explanatory data only. A later native operation
 * must bind the original canonical evidence to a fresh approved capability.
 */
enum BedrockInstallationDiscoveryResult {
  Located(candidate:BedrockInstallationCandidate);
  Missing(problem:BedrockDiscoveryProblem);
  Relocated(value:BedrockCandidateProblem);
  Inaccessible(problem:BedrockDiscoveryProblem);
  Uncertain(problem:BedrockDiscoveryProblem);
  Ambiguous(value:BedrockCandidateProblem);
  Rejected(problem:BedrockDiscoveryProblem);
}

private typedef CandidateInventory = {
  final supported:Array<BedrockInstallationCandidate>;
  final relocated:Array<BedrockInstallationCandidate>;
  final malformedTerminal:Bool;
}

private final USERS = asciiHex("users");
private final GAMES = asciiHex("games");
private final COM_MOJANG = asciiHex(BEDROCK_DATA_FOLDER);
private final SHARED = asciiHex("shared");

/** Interprets one bounded host attempt without performing an effect. */
function discoverBedrockInstallation(
    attempt:BedrockDiscoveryAttempt):BedrockInstallationDiscoveryResult {
  return switch attempt {
    case Inaccessible:
      Inaccessible(problem(BedrockDiscoveryProblemKind.Inaccessible));
    case Uncertain:
      Uncertain(problem(BedrockDiscoveryProblemKind.Uncertain));
    case Complete(executionId, canonicalObservation):
      discoverComplete(executionId, canonicalObservation);
  };
}

private function discoverComplete(executionId:String,
    canonicalObservation:String):BedrockInstallationDiscoveryResult {
  final planned = switch bedrockDiscoveryPlan() {
    case Planned(value): value;
    case Rejected(_): return Rejected(problem(BedrockDiscoveryProblemKind.PlanInvalid));
  };
  final stored = switch TreeObservationCodec.decodeForPlannedExecution(
      canonicalObservation, planned, executionId) {
    case Decoded(value): value;
    case Rejected(error):
      return Rejected(problem(BedrockDiscoveryProblemKind.ObservationInvalid,
        0, error.code, error.path));
  };
  final inventory = inventory(stored);
  if (inventory.malformedTerminal)
    return Rejected(problem(BedrockDiscoveryProblemKind.ObservationInvalid));

  final all = inventory.supported.concat(inventory.relocated);
  if (all.length > 1)
    return Ambiguous(candidateProblem(all, problem(
      BedrockDiscoveryProblemKind.MultipleCandidates, all.length)));
  if (inventory.supported.length == 1)
    return Located(inventory.supported[0]);
  if (inventory.relocated.length == 1)
    return Relocated(candidateProblem(inventory.relocated, problem(
      BedrockDiscoveryProblemKind.RelocatedLayout, 1)));
  return Missing(problem(BedrockDiscoveryProblemKind.Missing));
}

private function inventory(stored:StoredTreeObservationV1):CandidateInventory {
  final supported:Array<BedrockInstallationCandidate> = [];
  final relocated:Array<BedrockInstallationCandidate> = [];
  var malformedTerminal = false;
  for (entry in stored.observation.entries)
    switch entry {
      case Directory(path):
        if (lastHex(path) != COM_MOJANG)
          continue;
        final candidate = candidateFor(path);
        if (isSupportedPath(path))
          supported.push(candidate);
        else
          relocated.push(candidate);
      case RegularFile(path, _):
        if (lastHex(path) == COM_MOJANG)
          malformedTerminal = true;
    }
  return {
    supported: supported,
    relocated: relocated,
    malformedTerminal: malformedTerminal
  };
}

private function isSupportedPath(path:ObservedRelativePath):Bool
  return path.segments.length == 4
    && path.segments[0].hex() == USERS
    && path.segments[2].hex() == GAMES
    && path.segments[3].hex() == COM_MOJANG;

private function candidateFor(path:ObservedRelativePath):BedrockInstallationCandidate {
  final exact = [for (segment in path.segments) segment.hex()].join("/");
  final profileKind = path.segments.length > 1 && path.segments[1].hex() == SHARED
    ? BedrockProfileKind.Shared
    : BedrockProfileKind.UserProfile;
  return {
    candidateId: 'sha256:${sha256Hex("gamecarry.minecraft-bedrock.installation@1\n" + exact)}',
    profileKind: profileKind
  };
}

private function lastHex(path:ObservedRelativePath):String
  return path.segments.length == 0 ? "" : path.segments[path.segments.length - 1].hex();

private function candidateProblem(values:Array<BedrockInstallationCandidate>,
    diagnostic:BedrockDiscoveryProblem):BedrockCandidateProblem
  return {candidates: values.copy(), problem: diagnostic};

private function problem(kind:BedrockDiscoveryProblemKind, candidateCount:Int = 0,
    ?contractCode:String, ?contractPath:String):BedrockDiscoveryProblem
  return {
    kind: kind,
    code: 'minecraft.bedrock.discovery.${kind.value()}',
    message: switch kind {
      case Missing: "No current Windows Bedrock installation was found in the documented users layout.";
      case RelocatedLayout: "A com.mojang directory exists outside the documented current layout.";
      case Inaccessible: "The host could not read the bounded Bedrock users subtree.";
      case Uncertain: "The host cannot prove that Bedrock discovery completed.";
      case MultipleCandidates: "More than one possible Bedrock installation was found; GameCarry will not guess.";
      case ObservationInvalid: "The discovery observation failed strict validation.";
      case PlanInvalid: "The built-in Bedrock discovery plan failed strict validation.";
    },
    candidateCount: candidateCount,
    contractCode: contractCode,
    contractPath: contractPath
  };

private function asciiHex(value:String):String {
  final result = new StringBuf();
  final hex = "0123456789abcdef";
  for (index in 0...value.length) {
    final code = value.charCodeAt(index);
    if (code == null || code > 0x7f)
      throw "The built-in Bedrock path must use ASCII.";
    result.add(hex.charAt(code >> 4));
    result.add(hex.charAt(code & 0x0f));
  }
  return result.toString();
}
