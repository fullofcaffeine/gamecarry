package gamecarry.auth.test;

import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.AuthenticationMethod;
import gamecarry.auth.AuthenticationResult;
import gamecarry.auth.AuthenticationState;
import gamecarry.auth.AuthorizationDecision;
import gamecarry.auth.PermissionPolicy;
import gamecarry.auth.Principal;
import gamecarry.auth.adapter.test.TestVerifiedAdapter;
import gamecarry.auth.gamecarry.GameCarryPermission;

abstract AccountId(String) from String to String {}

final class CatalogPolicy implements PermissionPolicy<AccountId, GameCarryPermission> {
  public function new() {}

  public function decide(principal:Principal<AccountId>, permission:GameCarryPermission):AuthorizationDecision {
    return switch permission {
      case ReadArchiveCatalog: Allowed;
      case DeleteArchive: Denied(PermissionRequired);
    };
  }
}

class Main {
  static function publicOutcome(result:AuthenticationResult<AccountId>):String {
    return switch result {
      case Anonymous: "anonymous";
      case Authenticated(_): "authenticated";
      case Rejected(ExpiredSession): "expired";
      case Rejected(_): "rejected";
    };
  }

  static function authenticatedDecision(context:AuthenticatedContext<AccountId>):AuthorizationDecision {
    return new CatalogPolicy().decide(context.principal, ReadArchiveCatalog);
  }

  static function main():Void {
    final methods:Array<AuthenticationMethod> = [Password];
    final state = TestVerifiedAdapter.authenticated(("account-1" : AccountId), {
      sessionId: "safe-session-reference",
      authenticatedAtMs: 1000,
      expiresAtMs: 2000,
      methods: methods
    });

    methods.push(ApiKey);

    final context = switch state {
      case Anonymous: throw "Expected an authenticated fixture.";
      case Authenticated(principal):
        if (principal.session.methods.length != 1) {
          throw "Authenticated facts retained a mutable adapter-owned array.";
        }
        TestVerifiedAdapter.context(principal);
    };

    final authenticated:AuthenticationResult<AccountId> = gamecarry.auth.AuthenticationResult.Authenticated(context);
    final anonymous:AuthenticationResult<AccountId> = gamecarry.auth.AuthenticationResult.Anonymous;
    final rejected:AuthenticationResult<AccountId> = gamecarry.auth.AuthenticationResult.Rejected(ExpiredSession);

    if (publicOutcome(authenticated) != "authenticated"
      || publicOutcome(anonymous) != "anonymous"
      || publicOutcome(rejected) != "expired") {
      throw "Authentication outcomes lost their distinct meaning.";
    }

    switch authenticatedDecision(context) {
      case Allowed: trace("Verified provider-neutral cafauth types and policy.");
      case Denied(_): throw "Expected catalog permission to be allowed.";
    }

    switch new CatalogPolicy().decide(context.principal, DeleteArchive) {
      case Denied(PermissionRequired): trace("Verified typed authorization denial.");
      case _: throw "Expected delete permission to be denied.";
    }
  }
}
