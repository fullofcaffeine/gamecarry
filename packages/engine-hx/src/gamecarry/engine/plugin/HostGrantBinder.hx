package gamecarry.engine.plugin;

import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.RestoreEffect;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.contracts.PluginAuthorityPlanCodec;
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
import tink.core.Future;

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

  public function new(digest:PlanDigest, requirements:Array<GrantRequirement>, effects:Array<FrozenEffect>) {
    this.digest = digest;
    this.requirements = requirements;
    this.effects = effects;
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
    return switch result {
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
