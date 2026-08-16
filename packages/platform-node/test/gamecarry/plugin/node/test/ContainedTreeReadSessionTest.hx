package gamecarry.plugin.node.test;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginExecutionTypes.SessionEffectResult;
import gamecarry.engine.plugin.PluginSessions.FilesystemReadSession;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import gamecarry.engine.plugin.native.NativeTreePayload;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreeOutcomeCode;
import gamecarry.engine.plugin.native.NativeTreeProtocol;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequenceResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeSessionTransport;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportCloseReason;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportEvent;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportWriteResult;
import gamecarry.plugin.node.ContainedTreeReadSession;
import haxe.io.Bytes;
import tink.core.Future;

private typedef ReadySessionFixture = {
  final session:ContainedTreeReadSession;
  final transport:FakeNativeTreeTransport;
  final enumerate:EnumerateTreeEffect;
  final read:ReadExactEffect;
}

/** Focused lifecycle checks for the disabled Haxe read-session facade. */
class ContainedTreeReadSessionTest {
  static final VALID_PLAN = '{
    "formatVersion":"gamecarry.backup-plan@2",
    "plugin":{"id":"synthetic.plugin","version":"1.0.0"},
    "platform":"macos",
    "requiredFeatures":["sha256"],
    "grantRequirements":[{
      "id":"read-game-data",
      "kind":"filesystemRead",
      "rootId":"game-data",
      "locator":{"kind":"knownFolder","catalogId":"roamingAppData","below":"SyntheticGame"},
      "minimumContainment":"nativeHandleRelativeStrict"
    }],
    "effects":[
      {
        "effectId":"enumerate-worlds",
        "kind":"enumerateTree",
        "requirementId":"read-game-data",
        "rootId":"game-data",
        "includes":["worlds/**"],
        "excludes":[],
        "limits":{"maxDepth":12,"maxEntries":1000,"maxFileBytes":"1048576","maxTotalBytes":"10485760"}
      },
      {
        "effectId":"read-world",
        "kind":"readExact",
        "requirementId":"read-game-data",
        "target":{"rootId":"game-data","relativePath":"worlds/alpha.dat"},
        "maxBytes":"1048576",
        "expectedContentDigest":null
      }
    ]
  }';

  public static function run():Void {
    verifyBindingAndObservedEvidence();
    verifyClosedOutcomeMapping();
    verifyBindingRejection();
    verifyOneActiveEffect();
    verifyCancellationSuppressesLateEvidence();
    verifyTransportFaultsBecomeUncertain();
    verifyWriteFailureBecomesUncertain();
  }

  static function verifyBindingAndObservedEvidence():Void {
    final fixture = readySession();
    var result:Null<SessionEffectResult> = null;
    fixture.session.enumerateTree(fixture.enumerate).handle(value -> result = value);
    assert(result == null, "an effect must wait for one terminal helper frame");
    final request = requireDecoded(fixture.transport.lastWrite());
    assert(request.messageType == NativeTreeMessageType.EnumerateTree
      && request.operationSequence.value() == 1,
      "the session must write the framed enumerate request with sequence one");

    final digest = "sha256:abababababababababababababababababababababababababababababababab";
    fixture.session.acceptTransportEvent(FrameReceived(helperFrame(
      NativeTreeMessageType.ObservedFacts,
      1,
      requirePayload(NativeTreePayload.encodeObservedDigest(digest))
    )));
    switch requireResult(result) {
      case Observed(evidence): assert(evidence.value() == digest,
        "the session must return only the validated evidence digest");
      default: fail("the valid observed frame did not produce observed evidence");
    }
  }

  static function verifyClosedOutcomeMapping():Void {
    assertOutcome(NativeTreeOutcomeCode.ExpectedDigestMismatch, false,
      ExecutionProblemKind.HostFailed, "expected digest mismatch must be a deterministic failure");
    assertOutcome(NativeTreeOutcomeCode.LimitExceeded, false,
      ExecutionProblemKind.HostFailed, "a native limit result must be a deterministic failure");
    assertOutcome(NativeTreeOutcomeCode.EntryChanged, false,
      ExecutionProblemKind.HostUncertain, "a changed entry must be uncertain");
    assertOutcome(NativeTreeOutcomeCode.RootNotContained, false,
      ExecutionProblemKind.HostUnsupported, "a containment rejection must be unsupported");
    assertOutcome(NativeTreeOutcomeCode.NativeOperationFailed, true,
      ExecutionProblemKind.HostUncertain, "an uncertain helper frame must remain uncertain");
  }

  static function verifyBindingRejection():Void {
    final transport = new FakeNativeTreeTransport();
    final session = new ContainedTreeReadSession(transport);
    var result:Null<SessionBindResult<FilesystemReadSession>> = null;
    session.beginBinding().handle(value -> result = value);
    session.acceptTransportEvent(FrameReceived(helperFrame(Hello, 0, NativeTreePayload.empty())));
    session.acceptTransportEvent(FrameReceived(helperFrame(BindRejected, 0,
      requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.RootNotContained)))));
    switch requireBinding(result) {
      case Rejected(problem):
        assert(problem.kind == ExecutionProblemKind.HostUnsupported,
          "a rejected native root must map to one redacted unsupported problem");
        assert(problem.message.indexOf("/") < 0,
          "a binding problem must not contain a native path");
      case Session(_): fail("a rejected root created a filesystem session");
    }
    assert(transport.closeCalls == 1 && transport.terminateCalls == 1,
      "root rejection must revoke the helper transport");
  }

  static function verifyCancellationSuppressesLateEvidence():Void {
    final fixture = readySession();
    var result:Null<SessionEffectResult> = null;
    fixture.session.readExact(fixture.read).handle(value -> result = value);
    fixture.session.requestCancellation();
    assertUncertain(requireResult(result), "cancellation must settle the active effect as uncertain");
    assert(fixture.transport.closeCalls == 1 && fixture.transport.terminateCalls == 1,
      "cancellation must close input and request process termination");

    fixture.session.acceptTransportEvent(FrameReceived(helperFrame(
      ObservedFacts,
      1,
      requirePayload(NativeTreePayload.encodeObservedDigest(
        "sha256:cdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcd"
      ))
    )));
    assertUncertain(requireResult(result), "a late helper frame must not replace the cancelled result");
  }

  static function verifyOneActiveEffect():Void {
    final fixture = readySession();
    var first:Null<SessionEffectResult> = null;
    fixture.session.readExact(fixture.read).handle(value -> first = value);

    var second:Null<SessionEffectResult> = null;
    fixture.session.enumerateTree(fixture.enumerate).handle(value -> second = value);
    assertUncertain(requireResult(second),
      "a second operation must not replace the active native operation");
    assert(first == null, "rejecting a second operation must not settle the first operation");
    assert(fixture.transport.writes.length == 2,
      "the session must write one root bind and only the first effect");

    final digest = "sha256:efefefefefefefefefefefefefefefefefefefefefefefefefefefefefefefef";
    fixture.session.acceptTransportEvent(FrameReceived(helperFrame(
      ObservedFacts,
      1,
      requirePayload(NativeTreePayload.encodeObservedDigest(digest))
    )));
    switch requireResult(first) {
      case Observed(evidence): assert(evidence.value() == digest,
        "the first operation must retain its exact terminal result");
      default: fail("the first operation lost ownership after a second request");
    }
  }

  static function verifyTransportFaultsBecomeUncertain():Void {
    final protocolFixture = readySession();
    var protocolResult:Null<SessionEffectResult> = null;
    protocolFixture.session.readExact(protocolFixture.read).handle(value -> protocolResult = value);
    protocolFixture.session.acceptTransportEvent(ProtocolRejected(NativeTreeProtocolProblem.MagicMismatch));
    assertUncertain(requireResult(protocolResult), "a protocol fault must settle without raw protocol details");

    final closeFixture = readySession();
    var closeResult:Null<SessionEffectResult> = null;
    closeFixture.session.readExact(closeFixture.read).handle(value -> closeResult = value);
    closeFixture.session.acceptTransportEvent(ProcessClosed(NativeTreeTransportCloseReason.HelperFailed));
    assertUncertain(requireResult(closeResult), "process exit before a terminal frame must be uncertain");
  }

  static function verifyWriteFailureBecomesUncertain():Void {
    final fixture = readySession();
    fixture.transport.nextWrite = FrameWriteRejected(NativeWriteFailed);
    var result:Null<SessionEffectResult> = null;
    fixture.session.readExact(fixture.read).handle(value -> result = value);
    assertUncertain(requireResult(result), "a native write failure can have an uncertain partial write");
    assert(fixture.transport.terminateCalls == 1,
      "a failed native write must revoke the helper transport");
  }

  static function assertOutcome(outcome:NativeTreeOutcomeCode, helperMarkedUncertain:Bool,
      expected:ExecutionProblemKind, label:String):Void {
    final fixture = readySession();
    var result:Null<SessionEffectResult> = null;
    fixture.session.readExact(fixture.read).handle(value -> result = value);
    fixture.session.acceptTransportEvent(FrameReceived(helperFrame(
      helperMarkedUncertain ? EffectUncertain : EffectFailed,
      1,
      requirePayload(NativeTreePayload.encodeOutcome(outcome))
    )));
    switch requireResult(result) {
      case Unsupported(problem):
        assert(expected == ExecutionProblemKind.HostUnsupported,
          '$label: expected another result category');
        assertClosedProblem(problem, expected, label);
      case Failed(problem):
        assert(expected == ExecutionProblemKind.HostFailed,
          '$label: expected another result category');
        assertClosedProblem(problem, expected, label);
      case Uncertain(problem):
        assert(expected == ExecutionProblemKind.HostUncertain,
          '$label: expected another result category');
        assertClosedProblem(problem, expected, label);
      case Observed(_): fail('$label: a closed problem produced observed evidence');
    }
  }

  static function assertClosedProblem(problem:ExecutionProblem,
      expected:ExecutionProblemKind, label:String):Void {
    assert(problem.kind == expected, '$label: got ${problem.code}');
    final serialized = haxe.Json.stringify(problem);
    assert(serialized.indexOf("SyntheticGame") < 0
      && serialized.indexOf("alpha.dat") < 0
      && serialized.indexOf("/Users/") < 0,
      '$label: a native or logical locator crossed the problem boundary');
  }

  static function readySession():ReadySessionFixture {
    final plan = requirePlan(PluginAuthorityPlanCodec.decodeBackupPlan(VALID_PLAN));
    final enumerate = switch plan.effects[0] {
      case EnumerateTree(value): value;
      default: return fail("the fixture did not contain an enumerate effect");
    };
    final read = switch plan.effects[1] {
      case ReadExact(value): value;
      default: return fail("the fixture did not contain a read effect");
    };
    final transport = new FakeNativeTreeTransport();
    final session = new ContainedTreeReadSession(transport);
    var binding:Null<SessionBindResult<FilesystemReadSession>> = null;
    session.beginBinding().handle(value -> binding = value);
    assert(binding == null, "binding must wait for the helper greeting and root result");
    session.acceptTransportEvent(FrameReceived(helperFrame(Hello, 0, NativeTreePayload.empty())));
    final bind = requireDecoded(transport.lastWrite());
    assert(bind.messageType == BindRoot && bind.operationSequence.value() == 0,
      "the helper greeting must cause one empty root-bind frame");
    session.acceptTransportEvent(FrameReceived(helperFrame(Ready, 0, NativeTreePayload.empty())));
    switch requireBinding(binding) {
      case Session(value): assert(value == session, "binding returned another session value");
      case Rejected(problem): fail('the ready helper was rejected: ${problem.code}');
    }
    return {
      session: session,
      transport: transport,
      enumerate: enumerate,
      read: read
    };
  }

  static function helperFrame(messageType:NativeTreeMessageType, sequence:Int,
      payload:Bytes):NativeTreeFrame
    return requireDecoded(requireFrame(NativeTreeProtocol.encode(
      messageType,
      requireSequence(sequence),
      payload
    )));

  static function requireSequence(value:Int):NativeTreeOperationSequence
    return switch NativeTreeOperationSequence.fromInt(value) {
      case Valid(sequence): sequence;
      case Invalid(problem): fail('invalid fixture sequence: $problem');
    };

  static function requireFrame(result:NativeTreeFrameEncodeResult):Bytes
    return switch result {
      case Encoded(bytes): bytes;
      case Rejected(problem): fail('fixture frame failed: $problem');
    };

  static function requireDecoded(value:Bytes):NativeTreeFrame
    return switch NativeTreeProtocol.decode(value) {
      case Decoded(frame): frame;
      case Rejected(problem): fail('fixture frame did not decode: $problem');
    };

  static function requirePayload(result:gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadEncodeResult):Bytes
    return switch result {
      case EncodedPayload(bytes): bytes;
      case RejectedPayload(problem): fail('fixture payload failed: $problem');
    };

  static function requirePlan(result:ContractDecodeResult<BackupPlanV2>):BackupPlanV2
    return switch result {
      case Decoded(plan): plan;
      case Rejected(problem): fail('fixture plan failed: $problem');
    };

  static function requireResult(value:Null<SessionEffectResult>):SessionEffectResult {
    if (value == null)
      return fail("the session result did not settle");
    return value;
  }

  static function requireBinding(value:Null<SessionBindResult<FilesystemReadSession>>)
      :SessionBindResult<FilesystemReadSession> {
    if (value == null)
      return fail("the binding result did not settle");
    return value;
  }

  static function assertUncertain(result:SessionEffectResult, label:String):Void
    switch result {
      case Uncertain(problem): assert(problem.kind == ExecutionProblemKind.HostUncertain,
        '$label: got ${problem.code}');
      default: fail('$label: expected uncertainty');
    }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  public static function fail<T>(message:String):T
    throw message;
}

private class FakeNativeTreeTransport implements NativeTreeSessionTransport {
  public final writes = new Array<Bytes>();
  public var nextWrite:NativeTreeTransportWriteResult = FrameWritten;
  public var closeCalls(default, null) = 0;
  public var terminateCalls(default, null) = 0;

  public function new() {}

  public function write(frame:Bytes):Future<NativeTreeTransportWriteResult> {
    writes.push(frame.sub(0, frame.length));
    final result = nextWrite;
    nextWrite = FrameWritten;
    return Future.sync(result);
  }

  public function closeInput():Bool {
    closeCalls++;
    return true;
  }

  public function terminate():Bool {
    terminateCalls++;
    return true;
  }

  public function lastWrite():Bytes {
    if (writes.length == 0)
      return ContainedTreeReadSessionTest.fail("the session did not write a frame");
    return writes[writes.length - 1];
  }
}
