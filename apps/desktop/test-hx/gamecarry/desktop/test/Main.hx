package gamecarry.desktop.test;

import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import genes.ts.Unknown;

/** Adversarial checks for the untrusted Electron message boundary. */
class Main {
  static function main():Void {
    acceptsTheExactInspectionRequest();
    rejectsUnknownVersionsAndFields();
    rejectsObjectsWithRuntimeBehavior();
    rejectsInvalidIdentifiersAndEventSequences();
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

private class CommandLike {
  public final formatVersion = "gamecarry.desktop.inspect-request@1";
  public final requestId = "desktop-test-class";

  public function new() {}
}
