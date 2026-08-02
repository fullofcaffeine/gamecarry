package gamecarry.cloud.rpc;

import genes.ts.Unknown;
import tink.core.Outcome;

/**
 * One Haxe-owned runtime contract shared by the server and Haxe client.
 *
 * `decode` admits an untrusted runtime value. `encode` revalidates a typed
 * value before exposing it to the JavaScript transport boundary.
 */
interface RpcSchema<T> {
  function decode(raw:Unknown):Outcome<T, RpcValidationFailure>;
  function encode(value:T):Outcome<Unknown, RpcValidationFailure>;
}
