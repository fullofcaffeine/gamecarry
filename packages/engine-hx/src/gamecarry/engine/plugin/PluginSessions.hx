package gamecarry.engine.plugin;

import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.FilesystemRequirement;
import gamecarry.contracts.PluginAuthorityPlan.ObserveProcessEffect;
import gamecarry.contracts.PluginAuthorityPlan.ProcessObservationRequirement;
import gamecarry.contracts.PluginAuthorityPlan.PublishExactEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.SessionEffectResult;
import tink.core.Future;

/** Common lifecycle shared by narrow, request-local host sessions. */
interface PluginSession {
  public function requestCancellation():Void;
  public function close():Void;
}

interface FilesystemReadSession extends PluginSession {
  public function enumerateTree(effect:EnumerateTreeEffect):Future<SessionEffectResult>;
  public function readExact(effect:ReadExactEffect):Future<SessionEffectResult>;
}

interface FilesystemWriteSession extends PluginSession {
  public function publishExact(effect:PublishExactEffect):Future<SessionEffectResult>;
}

interface ProcessObservationSession extends PluginSession {
  public function observe(effect:ObserveProcessEffect):Future<SessionEffectResult>;
}

enum SessionBindResult<T:PluginSession> {
  Session(value:T);
  Rejected(problem:ExecutionProblem);
}

/**
 * Trusted native composition point for logical requirements.
 *
 * Implementations may resolve native paths or handles internally. They must
 * never return those details to the deterministic plan or public execution API.
 */
interface PluginSessionFactory {
  public function bindFilesystemRead(
    requirement:FilesystemRequirement
  ):Future<SessionBindResult<FilesystemReadSession>>;
  public function bindFilesystemWrite(
    requirement:FilesystemRequirement
  ):Future<SessionBindResult<FilesystemWriteSession>>;
  public function bindProcessObservation(
    requirement:ProcessObservationRequirement
  ):Future<SessionBindResult<ProcessObservationSession>>;
}
