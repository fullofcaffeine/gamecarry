package gamecarry.desktop.test;

import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import genes.ts.Unknown;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.desktop.DesktopOperationAdapter;

/** Adversarial checks for the untrusted Electron message boundary. */
class Main {
  static function main():Void {
    acceptsTheExactInspectionRequest();
    rejectsUnknownVersionsAndFields();
    rejectsObjectsWithRuntimeBehavior();
    rejectsInvalidIdentifiersAndEventSequences();
    projectsSharedOperationEventsWithoutChangingMeaning();
  }

  static function projectsSharedOperationEventsWithoutChangingMeaning():Void {
    final event:OperationEvent = {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: "verify-operation-1",
      sequence: 2,
      phase: OperationPhase.Hashing,
      itemId: "entry-abc123",
      completedBytes: "4096",
      totalBytes: null,
      terminal: null
    };
    final projected = DesktopOperationAdapter.project("renderer-request-1", event);
    assert(projected != null && projected.event.sequence == 2
      && projected.event.completedBytes == "4096",
      "the desktop adapter must preserve the shared event semantics");
    TestObject.assignEvent(event, {completedBytes: "9999"});
    assert(projected.event.completedBytes == "4096",
      "the desktop adapter must not retain caller-owned event fields");
    assert(DesktopOperationAdapter.project("../../private", event) == null,
      "the desktop adapter must reject an invalid request identity");
  }

  static function acceptsTheExactInspectionRequest():Void {
    switch DesktopIpcCodec.inspectRequest(raw({
      formatVersion: "gamecarry.desktop.inspect-request@1",
      requestId: "desktop-test-1"
    })) {
      case Decoded(request):
        assert(request.requestId == "desktop-test-1", "The request ID must survive validation.");
      case Rejected(problem):
        fail('The valid request was rejected as ${problem.code}.');
    }
  }

  static function rejectsUnknownVersionsAndFields():Void {
    expectInspectRejection(raw({
      formatVersion: "gamecarry.desktop.inspect-request@2",
      requestId: "desktop-test-2"
    }), "version.major");

    expectInspectRejection(raw({
      formatVersion: "gamecarry.desktop.inspect-request@1",
      requestId: "desktop-test-3",
      archiveBytes: "AAAA"
    }), "field.object");
  }

  static function rejectsObjectsWithRuntimeBehavior():Void {
    final accessor = Unknown.fromBoundary(js.Syntax.code("Object.defineProperties({}, { formatVersion: { value: 'gamecarry.desktop.inspect-request@1', enumerable: true }, requestId: { enumerable: true, get() { throw new Error('must not run'); } } })"));
    expectInspectRejection(accessor, "field.unsafe-property");

    final instance = Unknown.fromBoundary(new CommandLike());
    expectInspectRejection(instance, "field.object");

    final hostileProxy = Unknown.fromBoundary(js.Syntax.code("new Proxy({}, { getPrototypeOf() { throw new Error('must stay private'); } })"));
    expectInspectRejection(hostileProxy, "field.object");
  }

  static function rejectsInvalidIdentifiersAndEventSequences():Void {
    expectInspectRejection(raw({
      formatVersion: "gamecarry.desktop.inspect-request@1",
      requestId: "../../private"
    }), "field.identifier");

    final result = DesktopIpcCodec.operationEvent(raw({
      formatVersion: "gamecarry.desktop.operation-event@1",
      requestId: "desktop-test-4",
      operationId: "desktop-inspect:desktop-test-4",
      sequence: 0,
      phase: "accepted"
    }));
    assert(rejectionCode(result) == "field.sequence", "Sequence zero must fail closed.");
  }

  static function expectInspectRejection(value:Unknown, expected:String):Void {
    final actual = rejectionCode(DesktopIpcCodec.inspectRequest(value));
    assert(actual == expected, 'Expected $expected but received $actual.');
  }

  static function rejectionCode<T>(result:DesktopDecodeResult<T>):String {
    return switch result {
      case Decoded(_): fail("The value was unexpectedly accepted.");
      case Rejected(problem): problem.code;
    };
  }

  static inline function raw<T>(value:T):Unknown
    return Unknown.fromBoundary(value);

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}

private typedef OperationEventMutation = {var completedBytes:String;}

@:native("Object")
private extern class TestObject {
  @:native("assign") static function assignEvent(target:OperationEvent,
    source:OperationEventMutation):OperationEvent;
}

private class CommandLike {
  public final formatVersion = "gamecarry.desktop.inspect-request@1";
  public final requestId = "desktop-test-class";

  public function new() {}
}
