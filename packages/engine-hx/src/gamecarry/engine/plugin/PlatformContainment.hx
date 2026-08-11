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

typedef PlatformContainmentReportWire = {
  final formatVersion:String;
  final boundary:String;
  final filesystemRead:String;
  final filesystemWrite:String;
  final processObserve:String;
}

/**
 * Closed statement of current plugin-execution support.
 *
 * A report is not a host observation, session, or grant. Every current field
 * is an unsupported reason. A future supported adapter needs a new reviewed
 * contract and the shared native containment conformance suite.
 */
class PlatformContainmentReport {
  public static inline final FORMAT_VERSION = "gamecarry.plugin-containment-report@1";

  public final boundary:PluginPlatformBoundary;
  public final filesystemRead:UnsupportedContainmentReason;
  public final filesystemWrite:UnsupportedContainmentReason;
  public final processObserve:UnsupportedContainmentReason;

  public function new(boundary:PluginPlatformBoundary, filesystemRead:UnsupportedContainmentReason,
      filesystemWrite:UnsupportedContainmentReason, processObserve:UnsupportedContainmentReason) {
    this.boundary = boundary;
    this.filesystemRead = filesystemRead;
    this.filesystemWrite = filesystemWrite;
    this.processObserve = processObserve;
  }

  public function toJSON():PlatformContainmentReportWire
    return {
      formatVersion: FORMAT_VERSION,
      boundary: boundary.value(),
      filesystemRead: filesystemRead.value(),
      filesystemWrite: filesystemWrite.value(),
      processObserve: processObserve.value()
    };
}

/** Exact reports for the native boundaries that exist in the current product. */
class CurrentPlatformContainmentReports {
  public static function all():Array<PlatformContainmentReport>
    return [nodeStorage(), electronRenderer(), expoSelectedDocument()];

  public static function nodeStorage():PlatformContainmentReport
    return new PlatformContainmentReport(NodeStorage, RecursiveContainmentNotProven,
      RecursiveContainmentNotProven, ProcessObservationNotProven);

  public static function electronRenderer():PlatformContainmentReport
    return new PlatformContainmentReport(ElectronRenderer, PresentationOnly,
      PresentationOnly, PresentationOnly);

  public static function expoSelectedDocument():PlatformContainmentReport
    return new PlatformContainmentReport(ExpoSelectedDocument, SingleSelectedDocumentOnly,
      SingleSelectedDocumentOnly, ProcessObservationNotProven);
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
      _requirement:FilesystemRequirement):SessionBindResult<FilesystemReadSession> {
    return Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported));
  }

  public function bindFilesystemWrite(
      _requirement:FilesystemRequirement):SessionBindResult<FilesystemWriteSession> {
    return Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported));
  }

  public function bindProcessObservation(
      _requirement:ProcessObservationRequirement):SessionBindResult<ProcessObservationSession> {
    return Rejected(new ExecutionProblem(ExecutionProblemKind.HostUnsupported));
  }
}
