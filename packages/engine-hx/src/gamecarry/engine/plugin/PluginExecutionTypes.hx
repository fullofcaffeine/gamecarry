package gamecarry.engine.plugin;

import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;
import tink.core.Future;

/** A request-local execution identity. It is not a durable plan identity. */
@:allow(gamecarry.engine.plugin.HostGrantBinder)
abstract ExecutionId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ExecutionId
    return new ExecutionId(value);

  public inline function value():String
    return this;
}

/** Closed problem kinds that cannot carry a native path or raw host error. */
@:ts.type('"approvalRejected" | "planInvalid" | "executionIdInvalid" | "bindingRejected" | "requirementDuplicate" | "executionClosed" | "executionCancelled" | "executionBusy" | "effectUnknown" | "effectRunning" | "effectReplayed" | "sessionMissing" | "sessionMismatch" | "hostUnsupported" | "hostFailed" | "hostUncertain"')
enum abstract ExecutionProblemKind(String) {
  final ApprovalRejected = "approvalRejected";
  final PlanInvalid = "planInvalid";
  final ExecutionIdInvalid = "executionIdInvalid";
  final BindingRejected = "bindingRejected";
  final RequirementDuplicate = "requirementDuplicate";
  final ExecutionClosed = "executionClosed";
  final ExecutionCancelled = "executionCancelled";
  final ExecutionBusy = "executionBusy";
  final EffectUnknown = "effectUnknown";
  final EffectRunning = "effectRunning";
  final EffectReplayed = "effectReplayed";
  final SessionMissing = "sessionMissing";
  final SessionMismatch = "sessionMismatch";
  final HostUnsupported = "hostUnsupported";
  final HostFailed = "hostFailed";
  final HostUncertain = "hostUncertain";

  public inline function value():String
    return this;
}

/** Stable, redacted information that is safe to include in a rejection. */
class ExecutionProblem {
  public final kind:ExecutionProblemKind;
  public final code:String;
  public final message:String;

  public function new(kind:ExecutionProblemKind) {
    this.kind = kind;
    this.code = 'plugin.execution.${kind.value()}';
    this.message = switch kind {
      case ApprovalRejected: "Trusted host policy rejected the exact plan.";
      case PlanInvalid: "The plan failed strict validation.";
      case ExecutionIdInvalid: "The execution ID issuer returned an invalid value.";
      case BindingRejected: "The host could not bind an approved requirement.";
      case RequirementDuplicate: "A requirement was bound more than once.";
      case ExecutionClosed: "This execution is closed.";
      case ExecutionCancelled: "This execution was cancelled before this effect started.";
      case ExecutionBusy: "Another effect is already running.";
      case EffectUnknown: "The requested effect is not part of this execution.";
      case EffectRunning: "The requested effect is already running.";
      case EffectReplayed: "The requested effect already finished.";
      case SessionMissing: "The approved requirement has no bound session.";
      case SessionMismatch: "The bound session does not match the frozen effect.";
      case HostUnsupported: "The host cannot safely perform this effect.";
      case HostFailed: "The host reported that the effect failed.";
      case HostUncertain: "The host cannot prove the effect outcome.";
    };
  }
}

/** Exact facts presented to the trusted approval verifier. */
typedef PluginApprovalRequest = {
  final planDigest:PlanDigest;
  final requirementIds:Array<GrantRequirementId>;
  final effectIds:Array<EffectId>;
}

enum PluginApprovalDecision {
  Approved;
  Rejected(problem:ExecutionProblem);
}

/** Host-owned approval policy. A downloaded plugin cannot implement this port. */
interface PluginApprovalVerifier {
  public function verify(request:PluginApprovalRequest):PluginApprovalDecision;
}

/** Host-owned source of fresh execution identities. */
interface ExecutionIdIssuer {
  public function issue():String;
}

/** Canonical SHA-256 identity of immutable evidence. */
abstract EvidenceDigest(String) {
  static final FORMAT = ~/^sha256:[0-9a-f]{64}$/;

  private inline function new(value:String)
    this = value;

  public static function parse(value:String):Null<EvidenceDigest>
    return FORMAT.match(value) ? new EvidenceDigest(value) : null;

  public inline function value():String
    return this;
}

/** Result reported by one capability-specific host session. */
enum SessionEffectResult {
  Observed(evidenceDigest:EvidenceDigest);
  Unsupported(problem:ExecutionProblem);
  Failed(problem:ExecutionProblem);
  Uncertain(problem:ExecutionProblem);
}

/** Truthful scope of one completed effect attempt. */
@:ts.type('"observed" | "unsupported" | "failed" | "uncertain"')
enum abstract EffectDisposition(String) {
  final Observed = "observed";
  final Unsupported = "unsupported";
  final Failed = "failed";
  final Uncertain = "uncertain";

  public inline function value():String
    return this;
}

/**
 * A receipt for one actual session attempt.
 *
 * `Observed` means that the narrow host operation returned evidence. It does
 * not claim that a backup, restore, or deployment is verified.
 */
class PluginEffectReceipt {
  public final executionId:ExecutionId;
  public final planDigest:PlanDigest;
  public final effectId:EffectId;
  public final disposition:EffectDisposition;
  public final cancellationRequested:Bool;
  public final evidenceDigest:Null<EvidenceDigest>;
  public final problem:Null<ExecutionProblem>;

  @:allow(gamecarry.engine.plugin.BoundExecution)
  private function new(executionId:ExecutionId, planDigest:PlanDigest, effectId:EffectId,
      disposition:EffectDisposition, cancellationRequested:Bool, evidenceDigest:Null<EvidenceDigest>,
      problem:Null<ExecutionProblem>) {
    this.executionId = executionId;
    this.planDigest = planDigest;
    this.effectId = effectId;
    this.disposition = disposition;
    this.cancellationRequested = cancellationRequested;
    this.evidenceDigest = evidenceDigest;
    this.problem = problem;
  }
}

enum ExecutionStartResult {
  Started(receipt:Future<PluginEffectReceipt>);
  Rejected(problem:ExecutionProblem);
}

typedef CancellationResult = {
  final executionId:ExecutionId;
  final planDigest:PlanDigest;
  final activeEffectId:Null<EffectId>;
  final sessionNotified:Bool;
}

typedef CloseResult = {
  final executionId:ExecutionId;
  final planDigest:PlanDigest;
  final sessionCloseUncertain:Bool;
}

/** Safe inspection output. It is not accepted as an execution or grant. */
typedef BoundExecutionSummary = {
  final kind:String;
  final executionId:String;
  final planDigest:String;
}

enum BindExecutionResult {
  Bound(execution:BoundExecution);
  Rejected(problem:ExecutionProblem);
}
