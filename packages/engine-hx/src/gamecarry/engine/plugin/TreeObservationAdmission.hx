package gamecarry.engine.plugin;

import gamecarry.contracts.ArtifactCandidateSet.StoredArtifactCandidateSetV1;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.TreeObservation.TreeObservationDigest;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionId;

/** Closed, redacted reasons why evidence admission or projection stopped. */
@:ts.type('"executionClosed" | "executionCancelled" | "discoveryNotBound" | "receiptUnknown" | "receiptNotObserved" | "evidenceDigestMissing" | "evidenceDigestMismatch" | "observationRejected" | "processObservationRejected" | "effectAlreadyAdmitted" | "processEffectAlreadyAdmitted" | "admissionMissing" | "admissionDuplicate" | "admissionForeign" | "admissionConsumed" | "processAdmissionMissing" | "processAdmissionDuplicate" | "processAdmissionForeign" | "processAdmissionConsumed" | "unsupportedGrouping" | "candidateSetInvalid"')
enum abstract DiscoveryEvidenceProblemKind(String) {
  final ExecutionClosed = "executionClosed";
  final ExecutionCancelled = "executionCancelled";
  final DiscoveryNotBound = "discoveryNotBound";
  final ReceiptUnknown = "receiptUnknown";
  final ReceiptNotObserved = "receiptNotObserved";
  final EvidenceDigestMissing = "evidenceDigestMissing";
  final EvidenceDigestMismatch = "evidenceDigestMismatch";
  final ObservationRejected = "observationRejected";
  final ProcessObservationRejected = "processObservationRejected";
  final EffectAlreadyAdmitted = "effectAlreadyAdmitted";
  final ProcessEffectAlreadyAdmitted = "processEffectAlreadyAdmitted";
  final AdmissionMissing = "admissionMissing";
  final AdmissionDuplicate = "admissionDuplicate";
  final AdmissionForeign = "admissionForeign";
  final AdmissionConsumed = "admissionConsumed";
  final ProcessAdmissionMissing = "processAdmissionMissing";
  final ProcessAdmissionDuplicate = "processAdmissionDuplicate";
  final ProcessAdmissionForeign = "processAdmissionForeign";
  final ProcessAdmissionConsumed = "processAdmissionConsumed";
  final UnsupportedGrouping = "unsupportedGrouping";
  final CandidateSetInvalid = "candidateSetInvalid";

  public inline function value():String
    return this;
}

/** Stable diagnostics that never carry a native path, host error, or raw input. */
class DiscoveryEvidenceProblem {
  public final kind:DiscoveryEvidenceProblemKind;
  public final code:String;
  public final message:String;
  public final contractCode:Null<String>;
  public final contractPath:Null<String>;

  public function new(kind:DiscoveryEvidenceProblemKind, ?contractCode:String, ?contractPath:String) {
    this.kind = kind;
    this.code = 'plugin.discovery-evidence.${kind.value()}';
    this.contractCode = contractCode;
    this.contractPath = contractPath;
    this.message = switch kind {
      case ExecutionClosed: "This execution is closed.";
      case ExecutionCancelled: "This execution is cancelled.";
      case DiscoveryNotBound: "This execution was not bound to a planned discovery.";
      case ReceiptUnknown: "The receipt was not produced by this exact execution effect.";
      case ReceiptNotObserved: "The effect did not finish with usable observed evidence.";
      case EvidenceDigestMissing: "The observed receipt has no evidence digest.";
      case EvidenceDigestMismatch: "The canonical observation bytes do not match the receipt evidence digest.";
      case ObservationRejected: "The tree observation failed strict validation.";
      case ProcessObservationRejected: "The process observation failed strict validation.";
      case EffectAlreadyAdmitted: "This effect already admitted one tree observation.";
      case ProcessEffectAlreadyAdmitted: "This effect already admitted one process observation.";
      case AdmissionMissing: "Every discovery rule needs one admitted tree observation.";
      case AdmissionDuplicate: "The same admission lease was supplied more than once.";
      case AdmissionForeign: "An admission lease does not belong to this execution.";
      case AdmissionConsumed: "An admission lease was already consumed by candidate projection.";
      case ProcessAdmissionMissing: "Every process precondition needs one admitted observation.";
      case ProcessAdmissionDuplicate: "The same process admission lease was supplied more than once.";
      case ProcessAdmissionForeign: "A process admission lease does not belong to this execution.";
      case ProcessAdmissionConsumed: "A process admission lease was already consumed by precondition evaluation.";
      case UnsupportedGrouping: "This discovery grouping does not yet have proven projection semantics.";
      case CandidateSetInvalid: "The generated candidate set failed strict validation.";
    };
  }
}

/** Safe inspection of a live lease. This record cannot recreate the lease. */
typedef AdmittedTreeObservationSummary = {
  final kind:String;
  final executionId:String;
  final effectId:String;
  final observationDigest:String;
}

/**
 * One request-local admission minted by an exact still-open execution.
 *
 * Generated-language code can forge a class-shaped object or change its public
 * summary fields. `BoundExecution` accepts only the exact object it stored and
 * uses a separate private evidence snapshot for every decision.
 */
@:allow(gamecarry.engine.plugin.BoundExecution)
class AdmittedTreeObservation {
  public final executionId:ExecutionId;
  public final effectId:EffectId;
  public final observationDigest:TreeObservationDigest;

  private function new(executionId:ExecutionId, effectId:EffectId, observationDigest:TreeObservationDigest) {
    this.executionId = executionId;
    this.effectId = effectId;
    this.observationDigest = observationDigest;
  }

  public function toJSON():AdmittedTreeObservationSummary
    return {
      kind: "nonReplayableTreeObservationAdmission",
      executionId: executionId.value(),
      effectId: effectId.value(),
      observationDigest: observationDigest.value()
    };
}

enum TreeObservationAdmissionResult {
  Admitted(value:AdmittedTreeObservation);
  Rejected(problem:DiscoveryEvidenceProblem);
}

enum ArtifactCandidateProjectionResult {
  Projected(value:StoredArtifactCandidateSetV1);
  PreconditionNotSatisfied(value:gamecarry.engine.plugin.ProcessObservationAdmission.ProcessPreconditionBlock);
  Rejected(problem:DiscoveryEvidenceProblem);
}
