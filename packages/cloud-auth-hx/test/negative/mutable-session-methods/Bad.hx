package;

import gamecarry.auth.AuthenticationMethod;
import gamecarry.auth.SessionFacts;

class Bad {
  static function main():Void {
    final session:SessionFacts = {
      sessionId: "safe-session-reference",
      authenticatedAtMs: 0,
      expiresAtMs: 1,
      methods: [Password]
    };

    session.methods.push(ApiKey);
  }
}
