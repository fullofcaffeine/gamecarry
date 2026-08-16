package gamecarry.auth.adapter.rpc;

import gamecarry.auth.AuthenticationState;
import gamecarry.auth.trusted.VerifiedPrincipalFactory;
import gamecarry.cloud.rpc.schema.SafeRpcRecord;
import gamecarry.cloud.rpc.schema.SafeRpcRecord.RpcPropertyRead;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;

/**
 * Admits the safe authentication state from a separately generated package.
 *
 * Genes gives each generated `Principal` class a nominal TypeScript identity.
 * This boundary validates inert fields and reconstructs the local identity.
 */
@:expose("adoptRpcAuthentication")
@:genes.moduleFunction("adoptRpcAuthentication")
function adoptRpcAuthentication(
  raw:Unknown
):Null<AuthenticationState<String>> {
  final state = SafeRpcRecord.fromUnknown(raw);
  if (state == null || !state.hasExactKeys(["kind", "principal"]))
    return null;

  return switch ownString(state, "kind") {
    case "anonymous":
      switch state.read("principal") {
        case Present(value) if (value == null):
          AuthenticationState.Anonymous;
        case Missing | Unsafe | Present(_): null;
      };
    case "authenticated": authenticated(state);
    case _: null;
  };
}

function authenticated(
  state:SafeRpcRecord
):Null<AuthenticationState<String>> {
  final principal = ownRecord(state, "principal");
  if (principal == null || !principal.hasExactKeys(["id", "session"]))
    return null;
  final id = ownString(principal, "id");
  final session = ownRecord(principal, "session");
  if (id == null || id.length == 0 || id.length > 512 || session == null
    || !session.hasExactKeys([
      "sessionId",
      "authenticatedAtMs",
      "expiresAtMs",
      "methods"
    ]))
    return null;

  final sessionId = ownString(session, "sessionId");
  final authenticatedAtMs = ownFiniteNumber(session, "authenticatedAtMs");
  final expiresAtMs = ownFiniteNumber(session, "expiresAtMs");
  final methods = ownArray(session, "methods");
  if (sessionId == null || sessionId.length == 0 || sessionId.length > 512
    || authenticatedAtMs == null || authenticatedAtMs < 0
    || expiresAtMs == null || expiresAtMs <= authenticatedAtMs
    || methods == null || methods.length != 0)
    return null;

  return VerifiedPrincipalFactory.authenticated(id, {
    sessionId: sessionId,
    authenticatedAtMs: authenticatedAtMs,
    expiresAtMs: expiresAtMs,
    methods: []
  });
}

function ownRecord(
  object:SafeRpcRecord,
  name:String
):Null<SafeRpcRecord> {
  return switch object.read(name) {
    case Present(value): SafeRpcRecord.fromUnknown(value);
    case Missing | Unsafe: null;
  };
}

function ownString(
  object:SafeRpcRecord,
  name:String
):Null<String> {
  return switch object.read(name) {
    case Present(value): UnknownNarrow.string(value);
    case Missing | Unsafe: null;
  };
}

function ownFiniteNumber(
  object:SafeRpcRecord,
  name:String
):Null<Float> {
  return switch object.read(name) {
    case Present(value): UnknownNarrow.finiteNumber(value);
    case Missing | Unsafe: null;
  };
}

function ownArray(
  object:SafeRpcRecord,
  name:String
):Null<Array<Unknown>> {
  final source = switch object.read(name) {
    case Present(value): UnknownNarrow.array(value);
    case Missing | Unsafe: null;
  };
  if (source == null)
    return null;
  final length = switch SafeRpcRecord.readOwn(
    Unknown.fromBoundary(source),
    "length"
  ) {
    case Present(value): UnknownNarrow.int32(value);
    case Missing | Unsafe: null;
  };
  return length == 0 ? [] : null;
}
