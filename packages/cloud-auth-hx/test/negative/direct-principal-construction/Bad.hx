package;

import gamecarry.auth.Principal;

class Bad {
  static function main():Void {
    new Principal("forged", {
      sessionId: "forged",
      authenticatedAtMs: 0,
      expiresAtMs: 1,
      methods: []
    });
  }
}
