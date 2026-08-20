package gamecarry.engine.plugin;

import gamecarry.contracts.ArtifactCandidateSetCodec;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.RestoreEffect;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinitionCodec;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.ProcessObservationCodec;
import gamecarry.contracts.TreeObservationCodec;
import gamecarry.engine.plugin.PluginExecutionTypes.BindExecutionResult;
import gamecarry.engine.plugin.PluginExecutionTypes.BoundExecutionSummary;
import gamecarry.engine.plugin.PluginExecutionTypes.CancellationResult;
import gamecarry.engine.plugin.PluginExecutionTypes.CloseResult;
import gamecarry.engine.plugin.PluginExecutionTypes.EffectDisposition;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionId;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionIdIssuer;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionStartResult;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalDecision;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalVerifier;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginEffectReceipt;
import gamecarry.engine.plugin.PluginExecutionTypes.SessionEffectResult;
import gamecarry.engine.plugin.PluginSessions.FilesystemReadSession;
import gamecarry.engine.plugin.PluginSessions.FilesystemWriteSession;
import gamecarry.engine.plugin.PluginSessions.PluginSession;
import gamecarry.engine.plugin.PluginSessions.PluginSessionFactory;
import gamecarry.engine.plugin.PluginSessions.ProcessObservationSession;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import gamecarry.engine.plugin.ProcessObservationAdmission.AdmittedProcessObservation;
import gamecarry.engine.plugin.ProcessObservationAdmission.ProcessObservationAdmissionResult;
import gamecarry.engine.plugin.ProcessObservationAdmission.ProcessPreconditionBlock;
import gamecarry.engine.plugin.ProcessObservationAdmission.ProcessPreconditionBlockState;
import gamecarry.engine.plugin.TreeObservationAdmission.AdmittedTreeObservation;
import gamecarry.engine.plugin.TreeObservationAdmission.ArtifactCandidateProjectionResult;
import gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblem;
import gamecarry.engine.plugin.TreeObservationAdmission.TreeObservationAdmissionResult;
import tink.core.Future;

private class CompletedEffectEvidence {
  public final receipt:PluginEffectReceipt;
  public final disposition:EffectDisposition;
  public final cancellationRequested:Bool;
  public final evidenceDigest:Null<gamecarry.engine.plugin.PluginExecutionTypes.EvidenceDigest>;

  public function new(receipt:PluginEffectReceipt) {
    this.receipt = receipt;
    this.disposition = receipt.disposition;
    this.cancellationRequested = receipt.cancellationRequested;
    this.evidenceDigest = receipt.evidenceDigest;
  }
}

private class AdmittedTreeEvidence {
  public final lease:AdmittedTreeObservation;
  public final stored:gamecarry.contracts.TreeObservation.StoredTreeObservationV1;

  public function new(lease:AdmittedTreeObservation,
      stored:gamecarry.contracts.TreeObservation.StoredTreeObservationV1) {
    this.lease = lease;
    this.stored = stored;
  }
}

private class AdmittedProcessEvidence {
  public final lease:AdmittedProcessObservation;
  public final stored:StoredProcessObservationV1;

  public function new(lease:AdmittedProcessObservation, stored:StoredProcessObservationV1) {
    this.lease = lease;
    this.stored = stored;
  }
}

private enum FrozenEffect {
  Backup(value:BackupEffect);
  Restore(value:RestoreEffect);
}

private enum BoundSession {
  Read(value:FilesystemReadSession);
  Write(value:FilesystemWriteSession);
  Process(value:ProcessObservationSession);
}

private enum EffectLifecycle {
  Pending;
  Running;
  Finished;
}

private class FrozenExecutionPlan {
  public final digest:PlanDigest;
  public final requirements:Array<GrantRequirement>;
  public final effects:Array<FrozenEffect>;
  public final discovery:Null<gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1>;

  public function new(digest:PlanDigest, requirements:Array<GrantRequirement>,
      effects:Array<FrozenEffect>,
      ?discovery:gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1) {
    this.digest = digest;
    this.requirements = requirements;
    this.effects = effects;
    this.discovery = discovery;
  }
}

/**
 * Converts one validated, approved logical plan into private host sessions.
 *
 * Binding is all-or-nothing. A failure closes every session already opened for
 * this request. No session or native locator is returned to the caller.
 */
class HostGrantBinder {
  static final EXECUTION_ID = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;

  final approvals:PluginApprovalVerifier;
  final sessionFactory:PluginSessionFactory;
  final executionIds:ExecutionIdIssuer;

  public function new(approvals:PluginApprovalVerifier, sessionFactory:PluginSessionFactory,
      executionIds:ExecutionIdIssuer) {
    this.approvals = approvals;
    this.sessionFactory = sessionFactory;
    this.executionIds = executionIds;
  }

  public function bindBackup(plan:BackupPlanV2):Future<BindExecutionResult> {
    final canonical = PluginAuthorityPlanCodec.encodeBackupPlan(plan);
    return switch PluginAuthorityPlanCodec.decodeBackupPlan(canonical) {
      case Rejected(error):
        Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(PlanInvalid)));
      case Decoded(snapshot):
        bind(new FrozenExecutionPlan(PluginAuthorityPlanCodec.backupPlanDigest(snapshot),
          snapshot.grantRequirements, snapshot.effects.map(effect -> FrozenEffect.Backup(effect))));
    };
  }

  /** Binds both immutable halves of one discovery before any host session opens. */
  public function bindDiscovery(
      planned:gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1):Future<BindExecutionResult> {
    return switch PluginDiscoveryDefinitionCodec.snapshotPlanned(planned) {
      case Rejected(_):
        Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(PlanInvalid)));
      case Decoded(snapshot):
        final authorityPlan = snapshot.authorityPlan.plan;
        bind(new FrozenExecutionPlan(snapshot.authorityPlan.planDigest,
          authorityPlan.grantRequirements,
          authorityPlan.effects.map(effect -> FrozenEffect.Backup(effect)), snapshot));
    };
  }

  public function bindRestore(plan:RestorePlanV2):Future<BindExecutionResult> {
    final canonical = PluginAuthorityPlanCodec.encodeRestorePlan(plan);
    return switch PluginAuthorityPlanCodec.decodeRestorePlan(canonical) {
      case Rejected(error):
        Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(PlanInvalid)));
      case Decoded(snapshot):
        bind(new FrozenExecutionPlan(PluginAuthorityPlanCodec.restorePlanDigest(snapshot),
          snapshot.grantRequirements, snapshot.effects.map(effect -> FrozenEffect.Restore(effect))));
    };
  }

  function bind(plan:FrozenExecutionPlan):Future<BindExecutionResult> {
    final requirementIds = plan.requirements.map(requirementId);
    final effectIds = plan.effects.map(effectId);
    var approval:PluginApprovalDecision;
    try {
      approval = approvals.verify({
        planDigest: plan.digest,
        requirementIds: requirementIds.copy(),
        effectIds: effectIds.copy()
      });
    } catch (_:haxe.Exception) {
      return Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(ApprovalRejected)));
    }
    switch approval {
      case Rejected(problem): return Future.sync(BindExecutionResult.Rejected(problem));
      case Approved:
    }

    var executionIdText:String;
    try {
      executionIdText = executionIds.issue();
    } catch (_:haxe.Exception) {
      return Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(ExecutionIdInvalid)));
    }
    if (!EXECUTION_ID.match(executionIdText))
      return Future.sync(BindExecutionResult.Rejected(new ExecutionProblem(ExecutionIdInvalid)));

    final opened = new Map<String, BoundSession>();
    final openedList = new Array<PluginSession>();
    return bindNext(plan, ExecutionId.validated(executionIdText), opened, openedList, 0);
  }

  function bindNext(plan:FrozenExecutionPlan, executionId:ExecutionId,
      opened:Map<String, BoundSession>, openedList:Array<PluginSession>,
      index:Int):Future<BindExecutionResult> {
    if (index >= plan.requirements.length)
      return Future.sync(Bound(new BoundExecution(executionId, plan, opened, openedList)));

    final requirement = plan.requirements[index];
    return bindRequirement(requirement, opened, openedList).flatMap(binding -> switch binding {
      case Rejected(problem):
        Future.sync(BindExecutionResult.Rejected(
          closeSessions(openedList) ? problem : new ExecutionProblem(HostUncertain)));
      case Accepted:
        bindNext(plan, executionId, opened, openedList, index + 1);
    });
  }

  function bindRequirement(requirement:GrantRequirement, opened:Map<String, BoundSession>,
      openedList:Array<PluginSession>):Future<SessionAcceptance> {
    final id = requirementId(requirement).value();
    try {
      return switch requirement {
        case FilesystemRead(value):
          sessionFactory.bindFilesystemRead(value).map(result -> switch result {
            case Session(session): acceptSession(id, BoundSession.Read(session), session, opened, openedList);
            case Rejected(problem): SessionAcceptance.Rejected(problem);
          });
        case FilesystemWrite(value):
          sessionFactory.bindFilesystemWrite(value).map(result -> switch result {
            case Session(session): acceptSession(id, BoundSession.Write(session), session, opened, openedList);
            case Rejected(problem): SessionAcceptance.Rejected(problem);
          });
        case ProcessObserve(value):
          sessionFactory.bindProcessObservation(value).map(result -> switch result {
            case Session(session): acceptSession(id, BoundSession.Process(session), session, opened, openedList);
            case Rejected(problem): SessionAcceptance.Rejected(problem);
          });
      };
    } catch (_:haxe.Exception) {
      return Future.sync(SessionAcceptance.Rejected(new ExecutionProblem(BindingRejected)));
    }
  }

  static function acceptSession(id:String, bound:BoundSession, session:PluginSession,
      opened:Map<String, BoundSession>, openedList:Array<PluginSession>):SessionAcceptance {
    if (opened.exists(id)) {
      try session.close() catch (_:haxe.Exception) {}
      return Rejected(new ExecutionProblem(RequirementDuplicate));
    }
    opened.set(id, bound);
    openedList.push(session);
    return Accepted;
  }

  static function requirementId(requirement:GrantRequirement):GrantRequirementId
    return switch requirement {
      case FilesystemRead(value): value.id;
      case FilesystemWrite(value): value.id;
      case ProcessObserve(value): value.id;
    };

  static function effectId(effect:FrozenEffect):EffectId
    return switch effect {
      case Backup(EnumerateTree(value)): value.effectId;
      case Backup(ReadExact(value)): value.effectId;
      case Backup(ObserveProcess(value)): value.effectId;
      case Restore(PublishExact(value)): value.effectId;
    };

  static function closeSessions(values:Array<PluginSession>):Bool {
    var closed = true;
    for (session in values)
      try session.close() catch (_:haxe.Exception) closed = false;
    return closed;
  }
}

private enum SessionAcceptance {
  Accepted;
  Rejected(problem:ExecutionProblem);
}

/**
 * One approved execution with private, request-local sessions.
 *
 * The caller can select only an effect already frozen in the plan. It cannot
 * supply a path, native handle, replacement payload, or session.
 */
@:allow(gamecarry.engine.plugin.HostGrantBinder)
class BoundExecution {
  public final executionId:ExecutionId;
  public final planDigest:PlanDigest;

  final plan:FrozenExecutionPlan;
  final sessions:Map<String, BoundSession>;
  final sessionList:Array<PluginSession>;
  final lifecycle:Map<String, EffectLifecycle>;
  final completedReceipts:Map<String, CompletedEffectEvidence>;
  final admittedTrees:Map<String, AdmittedTreeEvidence>;
  final admittedProcesses:Map<String, AdmittedProcessEvidence>;
  final consumedTreeAdmissions:Map<String, Bool>;
  final consumedProcessAdmissions:Map<String, Bool>;
  var active:Null<ActiveEffect> = null;
  var cancelled = false;
  var closed = false;
  var sessionCloseUncertain = false;

  private function new(executionId:ExecutionId, plan:FrozenExecutionPlan,
      sessions:Map<String, BoundSession>, sessionList:Array<PluginSession>) {
    this.executionId = executionId;
    this.planDigest = plan.digest;
    this.plan = plan;
    this.sessions = sessions;
    this.sessionList = sessionList;
    this.lifecycle = new Map();
    this.completedReceipts = new Map();
    this.admittedTrees = new Map();
    this.admittedProcesses = new Map();
    this.consumedTreeAdmissions = new Map();
    this.consumedProcessAdmissions = new Map();
    for (effect in plan.effects)
      lifecycle.set(effectId(effect).value(), Pending);
  }

  public function effectIds():Array<EffectId>
    return plan.effects.map(effectId);

  /** JSON inspection deliberately excludes plans and host sessions. */
  public function toJSON():BoundExecutionSummary
    return {
      kind: "nonReplayablePluginExecution",
      executionId: executionId.value(),
      planDigest: planDigest.value()
    };

  public function execute(requested:EffectId):ExecutionStartResult {
    if (closed)
      return Rejected(new ExecutionProblem(ExecutionClosed));
    if (cancelled)
      return Rejected(new ExecutionProblem(ExecutionCancelled));
    if (active != null)
      return Rejected(new ExecutionProblem(ExecutionBusy));

    final id = requested.value();
    final effect = findEffect(id);
    if (effect == null)
      return Rejected(new ExecutionProblem(EffectUnknown));
    switch lifecycle.get(id) {
      case Pending:
      case Running:
        return Rejected(new ExecutionProblem(EffectRunning));
      case Finished:
        return Rejected(new ExecutionProblem(EffectReplayed));
      case null:
        return Rejected(new ExecutionProblem(EffectUnknown));
    }

    final session = sessionFor(effect);
    if (session == null)
      return Rejected(new ExecutionProblem(SessionMissing));

    lifecycle.set(id, Running);
    final running = new ActiveEffect(requested, session);
    active = running;
    var result:Future<SessionEffectResult>;
    try {
      result = dispatch(effect, session);
    } catch (_:haxe.Exception) {
      result = Future.sync(Uncertain(new ExecutionProblem(HostUncertain)));
    }
    final receipt = result.map(value -> finish(running, value));
    receipt.eager();
    return Started(receipt);
  }

  /**
   * Upgrades one canonical audit record into a request-local live admission.
   *
   * The exact receipt object, not its serializable fields, must have been
   * produced by this execution. The observation digest must also equal the
   * digest reported by that receipt.
   */
  public function admitTreeObservation(observationJson:String, receipt:PluginEffectReceipt):TreeObservationAdmissionResult {
    if (closed)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionClosed));
    if (cancelled)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionCancelled));

    final receiptEffectId = exactReceiptEffectId(receipt);
    if (receiptEffectId == null)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptUnknown));
    final completed = completedReceipts.get(receiptEffectId);
    if (completed == null || completed.disposition != EffectDisposition.Observed || completed.cancellationRequested)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptNotObserved));
    final evidenceDigest = completed.evidenceDigest;
    if (evidenceDigest == null)
      return Rejected(new DiscoveryEvidenceProblem(EvidenceDigestMissing));
    if (admittedTrees.exists(receiptEffectId))
      return Rejected(new DiscoveryEvidenceProblem(EffectAlreadyAdmitted));

    switch findEffect(receiptEffectId) {
      case Backup(EnumerateTree(_)):
      case _:
        return Rejected(new DiscoveryEvidenceProblem(ObservationRejected, "observation.binding.effect-kind", "$.effectId"));
    }
    final snapshot = plan.discovery;
    if (snapshot == null)
      return Rejected(new DiscoveryEvidenceProblem(DiscoveryNotBound));

    final stored = switch TreeObservationCodec.decodeForPlannedExecution(observationJson, snapshot, executionId.value()) {
      case Rejected(error):
        return Rejected(new DiscoveryEvidenceProblem(ObservationRejected, error.code, error.path));
      case Decoded(value): value;
    };
    if (stored.observation.effectId.value() != receiptEffectId)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptUnknown));
    if (stored.observationDigest.value() != evidenceDigest.value())
      return Rejected(new DiscoveryEvidenceProblem(EvidenceDigestMismatch));

    var ruleProjected = false;
    for (candidate in snapshot.definition.definition.rules)
      if (candidate.effectId.value() == receiptEffectId)
        ruleProjected = true;
    if (!ruleProjected)
      return Rejected(new DiscoveryEvidenceProblem(ObservationRejected, "observation.binding.definition-effect", "$.effectId"));
    final admission = new AdmittedTreeObservation(executionId, stored.observation.effectId, stored.observationDigest);
    admittedTrees[receiptEffectId] = new AdmittedTreeEvidence(admission, stored);
    return Admitted(admission);
  }

  /**
   * Upgrades one exact process audit record into a one-use live admission.
   *
   * A matching digest string is not enough. The receipt must be the exact
   * object produced by this execution, and the canonical bytes must bind the
   * same plan, execution, effect, requirement, and reviewed catalog identity.
   */
  public function admitProcessObservation(observationJson:String,
      receipt:PluginEffectReceipt):ProcessObservationAdmissionResult {
    if (closed)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionClosed));
    if (cancelled)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionCancelled));

    final receiptEffectId = exactReceiptEffectId(receipt);
    if (receiptEffectId == null)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptUnknown));
    final completed = completedReceipts.get(receiptEffectId);
    if (completed == null || completed.disposition != EffectDisposition.Observed
      || completed.cancellationRequested)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptNotObserved));
    final evidenceDigest = completed.evidenceDigest;
    if (evidenceDigest == null)
      return Rejected(new DiscoveryEvidenceProblem(EvidenceDigestMissing));
    if (admittedProcesses.exists(receiptEffectId))
      return Rejected(new DiscoveryEvidenceProblem(ProcessEffectAlreadyAdmitted));

    switch findEffect(receiptEffectId) {
      case Backup(ObserveProcess(_)):
      case _:
        return Rejected(new DiscoveryEvidenceProblem(ProcessObservationRejected,
          "process-observation.binding.effect-kind", "$.effectId"));
    }
    final snapshot = plan.discovery;
    if (snapshot == null)
      return Rejected(new DiscoveryEvidenceProblem(DiscoveryNotBound));

    final stored = switch ProcessObservationCodec.decodeForPlannedExecution(
        observationJson, snapshot, executionId.value()) {
      case Rejected(error):
        return Rejected(new DiscoveryEvidenceProblem(ProcessObservationRejected,
          error.code, error.path));
      case Decoded(value): value;
    };
    if (stored.observation.effectId.value() != receiptEffectId)
      return Rejected(new DiscoveryEvidenceProblem(ReceiptUnknown));
    if (stored.observationDigest.value() != evidenceDigest.value())
      return Rejected(new DiscoveryEvidenceProblem(EvidenceDigestMismatch));

    final admission = new AdmittedProcessObservation(executionId,
      stored.observation.effectId, stored.observationDigest,
      stored.observation.state);
    admittedProcesses[receiptEffectId] = new AdmittedProcessEvidence(admission, stored);
    return Admitted(admission);
  }

  /**
   * Consumes one exact live admission per discovery rule and returns durable,
   * non-authoritative candidate data. Version 1 admits only `eachMatch`.
   */
  public function projectArtifactCandidates(admissions:Array<AdmittedTreeObservation>,
      ?processAdmissions:Array<AdmittedProcessObservation>):ArtifactCandidateProjectionResult {
    if (closed)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionClosed));
    if (cancelled)
      return Rejected(new DiscoveryEvidenceProblem(ExecutionCancelled));
    final discovery = plan.discovery;
    if (discovery == null)
      return Rejected(new DiscoveryEvidenceProblem(AdmissionMissing));

    final suppliedProcesses = new Map<String, AdmittedProcessEvidence>();
    final seenProcesses:Array<AdmittedProcessObservation> = [];
    final suppliedProcessAdmissions = processAdmissions == null ? [] : processAdmissions;
    for (admission in suppliedProcessAdmissions) {
      for (prior in seenProcesses)
        if (prior == admission)
          return Rejected(new DiscoveryEvidenceProblem(ProcessAdmissionDuplicate));
      seenProcesses.push(admission);
      final admitted = exactProcessAdmission(admission);
      if (admitted == null)
        return Rejected(new DiscoveryEvidenceProblem(ProcessAdmissionForeign));
      final effectId = admitted.stored.observation.effectId.value();
      if (consumedProcessAdmissions.exists(effectId))
        return Rejected(new DiscoveryEvidenceProblem(ProcessAdmissionConsumed));
      suppliedProcesses[effectId] = admitted;
    }

    final requiredProcesses:Array<AdmittedProcessEvidence> = [];
    for (precondition in discovery.definition.definition.processPreconditions) {
      final admission = suppliedProcesses.get(precondition.effectId.value());
      if (admission == null)
        return Rejected(new DiscoveryEvidenceProblem(ProcessAdmissionMissing));
      requiredProcesses.push(admission);
    }
    if (suppliedProcessAdmissions.length != requiredProcesses.length)
      return Rejected(new DiscoveryEvidenceProblem(ProcessAdmissionForeign));

    final supplied = new Map<String, AdmittedTreeEvidence>();
    final seen:Array<AdmittedTreeObservation> = [];
    for (admission in admissions) {
      for (prior in seen)
        if (prior == admission)
          return Rejected(new DiscoveryEvidenceProblem(AdmissionDuplicate));
      seen.push(admission);
      final admitted = exactAdmission(admission);
      if (admitted == null)
        return Rejected(new DiscoveryEvidenceProblem(AdmissionForeign));
      final effectId = admitted.stored.observation.effectId.value();
      if (consumedTreeAdmissions.exists(effectId))
        return Rejected(new DiscoveryEvidenceProblem(AdmissionConsumed));
      supplied[effectId] = admitted;
    }

    final observations:Array<gamecarry.contracts.TreeObservation.StoredTreeObservationV1> = [];
    for (rule in discovery.definition.definition.rules) {
      final effectId = rule.effectId.value();
      final admission = supplied.get(effectId);
      if (admission == null)
        return Rejected(new DiscoveryEvidenceProblem(AdmissionMissing));
      observations.push(admission.stored);
    }
    if (admissions.length != observations.length)
      return Rejected(new DiscoveryEvidenceProblem(AdmissionForeign));

    for (index in 0...requiredProcesses.length) {
      final admission = requiredProcesses[index];
      final precondition = discovery.definition.definition.processPreconditions[index];
      if (precondition.expectedState == gamecarry.contracts.PluginDiscoveryDefinition.ProcessPreconditionExpectedState.Absent
        && admission.stored.observation.state == ObservedProcessState.Present) {
        consumeTreeEvidence(observations);
        consumeProcessEvidence(requiredProcesses);
        final blocked:ProcessPreconditionBlock = {
          effectId: admission.stored.observation.effectId,
          identity: admission.stored.observation.identity,
          state: ProcessPreconditionBlockState.Present,
          affectedRuleIds: precondition.appliesToRuleIds.map(ruleId -> ruleId)
        };
        return PreconditionNotSatisfied(blocked);
      }
    }

    final processObservations = requiredProcesses.map(value -> value.stored);
    final projected = switch ArtifactCandidateSetCodec.projectForPlannedExecution(
        discovery, executionId.value(), observations, processObservations) {
      case Rejected(error):
        if (error.code == "candidate.grouping.unsupported")
          return Rejected(new DiscoveryEvidenceProblem(UnsupportedGrouping, error.code, error.path));
        return Rejected(new DiscoveryEvidenceProblem(CandidateSetInvalid, error.code, error.path));
      case Decoded(value): value;
    };
    consumeTreeEvidence(observations);
    consumeProcessEvidence(requiredProcesses);
    return Projected(projected);
  }

  function consumeTreeEvidence(observations:Array<gamecarry.contracts.TreeObservation.StoredTreeObservationV1>):Void {
    for (observation in observations)
      consumedTreeAdmissions[observation.observation.effectId.value()] = true;
  }

  function consumeProcessEvidence(observations:Array<AdmittedProcessEvidence>):Void {
    for (observation in observations)
      consumedProcessAdmissions[observation.stored.observation.effectId.value()] = true;
  }

  public function cancel():CancellationResult {
    cancelled = true;
    final current = active;
    if (current != null)
      current.markCancellationBeforeSettlement();
    final notified = current != null && requestCancellation(current.session);
    return {
      executionId: executionId,
      planDigest: planDigest,
      activeEffectId: current == null ? null : current.effectId,
      sessionNotified: notified
    };
  }

  public function close():CloseResult {
    if (!closed) {
      closed = true;
      cancel();
      for (session in sessionList)
        try session.close() catch (_:haxe.Exception) sessionCloseUncertain = true;
    }
    return {
      executionId: executionId,
      planDigest: planDigest,
      sessionCloseUncertain: sessionCloseUncertain
    };
  }

  function finish(running:ActiveEffect, result:SessionEffectResult):PluginEffectReceipt {
    final id = running.effectId.value();
    lifecycle.set(id, Finished);
    if (active == running)
      active = null;
    final receipt = switch result {
      case Observed(evidenceDigest) if (running.cancellationRequestedBeforeSettlement):
        new PluginEffectReceipt(executionId, planDigest, running.effectId, EffectDisposition.Uncertain,
          true, null, new ExecutionProblem(HostUncertain));
      case Observed(evidenceDigest):
        new PluginEffectReceipt(executionId, planDigest, running.effectId, EffectDisposition.Observed,
          cancelled, evidenceDigest, null);
      case Unsupported(problem):
        new PluginEffectReceipt(executionId, planDigest, running.effectId, EffectDisposition.Unsupported,
          cancelled, null, problem);
      case Failed(problem):
        new PluginEffectReceipt(executionId, planDigest, running.effectId, EffectDisposition.Failed,
          cancelled, null, problem);
      case Uncertain(problem):
        new PluginEffectReceipt(executionId, planDigest, running.effectId, EffectDisposition.Uncertain,
          cancelled, null, problem);
    };
    completedReceipts[id] = new CompletedEffectEvidence(receipt);
    return receipt;
  }

  function exactReceiptEffectId(receipt:PluginEffectReceipt):Null<String> {
    for (id => exact in completedReceipts)
      if (exact.receipt == receipt)
        return id;
    return null;
  }

  function exactAdmission(admission:AdmittedTreeObservation):Null<AdmittedTreeEvidence> {
    for (exact in admittedTrees)
      if (exact.lease == admission)
        return exact;
    return null;
  }

  function exactProcessAdmission(admission:AdmittedProcessObservation):Null<AdmittedProcessEvidence> {
    for (exact in admittedProcesses)
      if (exact.lease == admission)
        return exact;
    return null;
  }

  function dispatch(effect:FrozenEffect, session:BoundSession):Future<SessionEffectResult>
    return switch [effect, session] {
      case [Backup(EnumerateTree(value)), Read(reader)]: reader.enumerateTree(value);
      case [Backup(ReadExact(value)), Read(reader)]: reader.readExact(value);
      case [Backup(ObserveProcess(value)), Process(observer)]: observer.observe(value);
      case [Restore(PublishExact(value)), Write(writer)]: writer.publishExact(value);
      default: Future.sync(Uncertain(new ExecutionProblem(SessionMismatch)));
    };

  function sessionFor(effect:FrozenEffect):Null<BoundSession>
    return sessions.get(requirementId(effect).value());

  function findEffect(id:String):Null<FrozenEffect> {
    for (effect in plan.effects)
      if (effectId(effect).value() == id)
        return effect;
    return null;
  }

  static function effectId(effect:FrozenEffect):EffectId
    return switch effect {
      case Backup(EnumerateTree(value)): value.effectId;
      case Backup(ReadExact(value)): value.effectId;
      case Backup(ObserveProcess(value)): value.effectId;
      case Restore(PublishExact(value)): value.effectId;
    };

  static function requirementId(effect:FrozenEffect):GrantRequirementId
    return switch effect {
      case Backup(EnumerateTree(value)): value.requirementId;
      case Backup(ReadExact(value)): value.requirementId;
      case Backup(ObserveProcess(value)): value.requirementId;
      case Restore(PublishExact(value)): value.requirementId;
    };

  static function requestCancellation(session:BoundSession):Bool {
    try {
      switch session {
        case Read(value): value.requestCancellation();
        case Write(value): value.requestCancellation();
        case Process(value): value.requestCancellation();
      }
      return true;
    } catch (_:haxe.Exception) {
      return false;
    }
  }
}

private class ActiveEffect {
  public final effectId:EffectId;
  public final session:BoundSession;
  public var cancellationRequestedBeforeSettlement(default, null) = false;

  public function new(effectId:EffectId, session:BoundSession) {
    this.effectId = effectId;
    this.session = session;
  }

  public function markCancellationBeforeSettlement():Void
    cancellationRequestedBeforeSettlement = true;
}
