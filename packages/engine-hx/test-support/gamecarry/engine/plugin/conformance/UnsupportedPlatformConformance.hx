package gamecarry.engine.plugin.conformance;

import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.FilesystemRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirement;
import gamecarry.contracts.PluginAuthorityPlan.ProcessObservationRequirement;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.engine.plugin.PlatformContainment.PlatformContainmentReport;
import gamecarry.engine.plugin.PlatformContainment.UnsupportedPlatformPluginSessionFactory;
import gamecarry.engine.plugin.HostGrantBinder;
import gamecarry.engine.plugin.PluginExecutionTypes.BindExecutionResult;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionIdIssuer;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalDecision;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalRequest;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalVerifier;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import gamecarry.engine.plugin.PluginSessions.PluginSession;
import tink.core.Future;

/** Shared zero-effect checks for every currently unsupported platform report. */
class UnsupportedPlatformConformance {
  public static function verify(report:PlatformContainmentReport, backup:BackupPlanV2,
      restore:RestorePlanV2):Void {
    final requirements = collect(backup, restore);
    final factory = new UnsupportedPlatformPluginSessionFactory(report);

    assertUnsupported(factory.bindFilesystemRead(requirements.read), '${report.boundary.value()} read');
    assertUnsupported(factory.bindFilesystemWrite(requirements.write), '${report.boundary.value()} write');
    assertUnsupported(factory.bindProcessObservation(requirements.process), '${report.boundary.value()} process');

    final backupFactory = new UnsupportedPlatformPluginSessionFactory(report);
    assertBindUnsupported(new HostGrantBinder(new ConformanceApproval(), backupFactory,
      new ConformanceExecutionIds()).bindBackup(backup), '${report.boundary.value()} backup');

    final restoreFactory = new UnsupportedPlatformPluginSessionFactory(report);
    assertBindUnsupported(new HostGrantBinder(new ConformanceApproval(), restoreFactory,
      new ConformanceExecutionIds()).bindRestore(restore), '${report.boundary.value()} restore');

    final encoded = haxe.Json.stringify(report);
    for (forbidden in ["/Users/", "C:\\", "file://", "content://", "token", "password", "session"])
      assert(encoded.toLowerCase().indexOf(forbidden.toLowerCase()) < 0,
        '${report.boundary.value()} report leaked "$forbidden"');
  }

  static function collect(backup:BackupPlanV2, restore:RestorePlanV2):RequirementSet {
    var read:Null<FilesystemRequirement> = null;
    var process:Null<ProcessObservationRequirement> = null;
    var write:Null<FilesystemRequirement> = null;
    for (requirement in backup.grantRequirements)
      switch requirement {
        case FilesystemRead(value): read = value;
        case ProcessObserve(value): process = value;
        case FilesystemWrite(_):
      }
    for (requirement in restore.grantRequirements)
      switch requirement {
        case FilesystemWrite(value): write = value;
        case FilesystemRead(_) | ProcessObserve(_):
      }
    if (read == null || write == null || process == null)
      throw "The conformance fixture is missing a required capability kind.";
    return {read: read, write: write, process: process};
  }

  static function assertUnsupported<T:PluginSession>(result:Future<SessionBindResult<T>>, label:String):Void
    switch requireImmediate(result, label) {
      case Session(_): throw '$label unexpectedly opened a session.';
      case Rejected(problem): assert(problem.kind == ExecutionProblemKind.HostUnsupported,
          '$label returned ${problem.code} instead of HostUnsupported.');
    }

  static function assertBindUnsupported(result:Future<BindExecutionResult>, label:String):Void
    switch requireImmediate(result, label) {
      case Bound(_): throw '$label unexpectedly created a bound execution.';
      case Rejected(problem): assert(problem.kind == ExecutionProblemKind.HostUnsupported,
          '$label returned ${problem.code} instead of HostUnsupported.');
    }

  static function requireImmediate<T>(future:Future<T>, label:String):T {
    var value:Null<T> = null;
    future.handle(result -> value = result);
    if (value == null)
      throw '$label did not settle immediately.';
    return value;
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}

private class ConformanceApproval implements PluginApprovalVerifier {
  public function new() {}

  public function verify(_request:PluginApprovalRequest):PluginApprovalDecision
    return Approved;
}

private class ConformanceExecutionIds implements ExecutionIdIssuer {
  public function new() {}

  public function issue():String
    return "platform-conformance-1";
}

private typedef RequirementSet = {
  final read:FilesystemRequirement;
  final write:FilesystemRequirement;
  final process:ProcessObservationRequirement;
}
