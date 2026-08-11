package gamecarry.engine.plugin;

import gamecarry.contracts.PluginAuthorityPlan.FilesystemRequirement;
import gamecarry.contracts.PluginAuthorityPlan.ProcessObservationRequirement;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginSessions.FilesystemReadSession;
import gamecarry.engine.plugin.PluginSessions.FilesystemWriteSession;
import gamecarry.engine.plugin.PluginSessions.PluginSessionFactory;
import gamecarry.engine.plugin.PluginSessions.ProcessObservationSession;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import tink.core.Future;

/** Current native boundaries that could otherwise be mistaken for plugin I/O. */
@:ts.type('"nodeStorage" | "electronRenderer" | "expoSelectedDocument"')
enum abstract PluginPlatformBoundary(String) {
  final NodeStorage = "nodeStorage";
  final ElectronRenderer = "electronRenderer";
  final ExpoSelectedDocument = "expoSelectedDocument";

  public inline function value():String
    return this;
}

/** Stable explanation for why one current boundary cannot execute plugins. */
@:ts.type('"recursiveContainmentNotProven" | "processObservationNotProven" | "presentationOnly" | "singleSelectedDocumentOnly"')
enum abstract UnsupportedContainmentReason(String) {
  final RecursiveContainmentNotProven = "recursiveContainmentNotProven";
  final ProcessObservationNotProven = "processObservationNotProven";
  final PresentationOnly = "presentationOnly";
  final SingleSelectedDocumentOnly = "singleSelectedDocumentOnly";

  public inline function value():String
    return this;
}

/** Exact runtime profile that has its own native conformance evidence. */
@:ts.type('"macos-darwin24-local-apfs-strict-tree-v1"')
enum abstract ContainmentProfileId(String) {
  final MacOsDarwin24LocalApfsStrictTreeV1 = "macos-darwin24-local-apfs-strict-tree-v1";

  public inline function value():String
    return this;
}

/** One closed support statement for one capability at one native boundary. */
enum ContainmentSupportState {
  Unsupported(reason:UnsupportedContainmentReason);
  Supported(profileId:ContainmentProfileId);
}

typedef ContainmentSupportStateWire = {
  final kind:String;
  final ?reason:String;
  final ?profileId:String;
}

typedef PlatformContainmentReportWire = {
  final formatVersion:String;
  final boundary:String;
  final filesystemRead:ContainmentSupportStateWire;
  final filesystemWrite:ContainmentSupportStateWire;
  final processObserve:ContainmentSupportStateWire;
}

/**
 * Closed statement of current plugin-execution support.
 *
 * A report is not a host observation, session, or grant. A supported state can
 * name only a reviewed profile with its own native conformance evidence.
 */
class PlatformContainmentReport {
  public static inline final FORMAT_VERSION = "gamecarry.plugin-containment-report@2";

  public final boundary:PluginPlatformBoundary;
  public final filesystemRead:ContainmentSupportState;
  public final filesystemWrite:ContainmentSupportState;
  public final processObserve:ContainmentSupportState;

  public function new(boundary:PluginPlatformBoundary, filesystemRead:ContainmentSupportState,
      filesystemWrite:ContainmentSupportState, processObserve:ContainmentSupportState) {
    this.boundary = boundary;
    this.filesystemRead = filesystemRead;
    this.filesystemWrite = filesystemWrite;
    this.processObserve = processObserve;
  }

  public function toJSON():PlatformContainmentReportWire
    return {
      formatVersion: FORMAT_VERSION,
      boundary: boundary.value(),
      filesystemRead: supportWire(filesystemRead),
      filesystemWrite: supportWire(filesystemWrite),
      processObserve: supportWire(processObserve)
    };

  static function supportWire(state:ContainmentSupportState):ContainmentSupportStateWire
    return switch state {
      case Unsupported(reason): {kind: "unsupported", reason: reason.value()};
      case Supported(profileId): {kind: "supported", profileId: profileId.value()};
    };
}

/** Exact reports for the native boundaries that exist in the current product. */
class CurrentPlatformContainmentReports {
  public static function all():Array<PlatformContainmentReport>
    return [nodeStorage(), electronRenderer(), expoSelectedDocument()];

  public static function nodeStorage():PlatformContainmentReport
    return new PlatformContainmentReport(NodeStorage, Unsupported(RecursiveContainmentNotProven),
      Unsupported(RecursiveContainmentNotProven), Unsupported(ProcessObservationNotProven));

  public static function electronRenderer():PlatformContainmentReport
    return new PlatformContainmentReport(ElectronRenderer, Unsupported(PresentationOnly),
      Unsupported(PresentationOnly), Unsupported(PresentationOnly));

  public static function expoSelectedDocument():PlatformContainmentReport
    return new PlatformContainmentReport(ExpoSelectedDocument, Unsupported(SingleSelectedDocumentOnly),
      Unsupported(SingleSelectedDocumentOnly), Unsupported(ProcessObservationNotProven));
}

/**
 * Fail-closed adapter for a boundary whose report has no supported effect.
 *
 * The class has no native host dependency and creates no session. Binding any
 * requirement returns `HostUnsupported` before an effect can start.
 */
class UnsupportedPlatformPluginSessionFactory implements PluginSessionFactory {
  public final report:PlatformContainmentReport;

  public function new(report:PlatformContainmentReport)
    this.report = report;

  public function bindFilesystemRead(
      _requirement:FilesystemRequirement):Future<SessionBindResult<FilesystemReadSession>> {
    return Future.sync(Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported)));
  }

  public function bindFilesystemWrite(
      _requirement:FilesystemRequirement):Future<SessionBindResult<FilesystemWriteSession>> {
    return Future.sync(Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported)));
  }

  public function bindProcessObservation(
      _requirement:ProcessObservationRequirement):Future<SessionBindResult<ProcessObservationSession>> {
    return Future.sync(Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported)));
  }
}
