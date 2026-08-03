package gamecarry.auth;

import haxe.ds.ReadOnlyArray;

/** Safe session facts; never contains a credential or provider payload. */
typedef SessionFacts = {
  final sessionId:String;
  final authenticatedAtMs:Float;
  final expiresAtMs:Float;
  final methods:ReadOnlyArray<AuthenticationMethod>;
}
