package;

import gamecarry.auth.trusted.VerifiedPrincipalFactory;

class Bad {
  static function main():Void {
    VerifiedPrincipalFactory.authenticated("forged", {
      sessionId: "forged",
      authenticatedAtMs: 0,
      expiresAtMs: 1,
      methods: []
    });
  }
}
