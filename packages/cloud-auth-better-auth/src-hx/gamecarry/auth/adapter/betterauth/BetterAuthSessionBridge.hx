package gamecarry.auth.adapter.betterauth;

import gamecarry.auth.AuthenticationResult;
import gamecarry.auth.AuthenticationRejection;
import gamecarry.auth.trusted.VerifiedPrincipalFactory;

typedef AuthenticationSnapshotSession = {
  final sessionId:String;
  final authenticatedAtMs:Float;
  final expiresAtMs:Float;
  final methods:Array<String>;
}

typedef AuthenticationSnapshotPrincipal = {
  final id:String;
  final session:AuthenticationSnapshotSession;
}

typedef AuthenticationSnapshot = {
  final kind:String;
  final principal:Null<AuthenticationSnapshotPrincipal>;
}

/** Precise ES number check; unlike global `isFinite`, this never coerces. */
@:native("Number")
private extern class NativeNumber {
  static function isFinite(value:Float):Bool;
}

/** Returns the portable result for a request with no supplied credential. */
@:expose("anonymous")
@:genes.moduleFunction("anonymous")
function anonymous():AuthenticationResult<String> {
  return Anonymous;
}

/** Returns one safe rejection without exposing provider diagnostics. */
@:expose("rejected")
@:genes.moduleFunction("rejected")
function rejected(reason:AuthenticationRejection):AuthenticationResult<String> {
  return Rejected(reason);
}

@:expose("isAnonymous")
@:genes.moduleFunction("isAnonymous")
function isAnonymous(result:AuthenticationResult<String>):Bool {
  return switch result {
    case Anonymous: true;
    case Authenticated(_) | Rejected(_): false;
  };
}

@:expose("isAuthenticated")
@:genes.moduleFunction("isAuthenticated")
function isAuthenticated(result:AuthenticationResult<String>):Bool {
  return switch result {
    case Authenticated(_): true;
    case Anonymous | Rejected(_): false;
  };
}

@:expose("rejectionCode")
@:genes.moduleFunction("rejectionCode")
function rejectionCode(result:AuthenticationResult<String>):Null<String> {
  return switch result {
    case Rejected(reason): Std.string(reason);
    case Anonymous | Authenticated(_): null;
  };
}

@:expose("principalId")
@:genes.moduleFunction("principalId")
function principalId(result:AuthenticationResult<String>):Null<String> {
  return switch result {
    case Authenticated(context): context.principal.id;
    case Anonymous | Rejected(_): null;
  };
}

/** Returns inert verified facts for admission by another generated package. */
@:expose("authenticationSnapshot")
@:genes.moduleFunction("authenticationSnapshot")
function authenticationSnapshot(
  result:AuthenticationResult<String>
):Null<AuthenticationSnapshot> {
  return switch result {
    case Anonymous: {kind: "anonymous", principal: null};
    case Authenticated(context):
      final principal = context.principal;
      {
        kind: "authenticated",
        principal: {
          id: principal.id,
          session: {
            sessionId: principal.session.sessionId,
            authenticatedAtMs: principal.session.authenticatedAtMs,
            expiresAtMs: principal.session.expiresAtMs,
            methods: []
          }
        }
      };
    case Rejected(_): null;
  };
}

/**
  Converts only bounded fields from a session already verified by Better Auth.

  Raw requests, cookies, tokens, provider profiles, and native errors never
  cross this boundary.
**/
@:expose("fromVerified")
@:genes.moduleFunction("fromVerified")
function fromVerified(userId:String, sessionId:String, createdAtMs:Float,
    expiresAtMs:Float, nowMs:Float,
    maxAuthenticationAgeMs:Float):AuthenticationResult<String> {
  if (userId.length == 0 || userId.length > 512 || sessionId.length == 0
    || sessionId.length > 512 || !NativeNumber.isFinite(createdAtMs)
    || !NativeNumber.isFinite(expiresAtMs) || !NativeNumber.isFinite(nowMs)
    || !NativeNumber.isFinite(maxAuthenticationAgeMs) || createdAtMs < 0
    || expiresAtMs < 0 || nowMs < 0 || maxAuthenticationAgeMs < 0) {
    return Rejected(InvalidCredential);
  }

  if (expiresAtMs <= nowMs)
    return Rejected(ExpiredSession);

  if (createdAtMs > nowMs || nowMs - createdAtMs > maxAuthenticationAgeMs)
    return Rejected(StaleSession);

  final state = VerifiedPrincipalFactory.authenticated(userId, {
    sessionId: sessionId,
    authenticatedAtMs: createdAtMs,
    expiresAtMs: expiresAtMs,
    // Better Auth's verified session result does not identify the original
    // login method. An empty list is more truthful than inventing Password,
    // OAuth, or another stronger fact at this adapter boundary.
    methods: []
  });

  return switch state {
    case Anonymous: Rejected(InvalidCredential);
    case Authenticated(principal):
      Authenticated(VerifiedPrincipalFactory.context(principal));
  };
}
