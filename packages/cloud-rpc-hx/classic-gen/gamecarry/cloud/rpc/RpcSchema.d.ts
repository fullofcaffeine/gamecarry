import {Outcome} from "../../../tink/core/Outcome.js"
import {RpcValidationFailure} from "./RpcValidationFailure.js"

/**
 * One Haxe-owned runtime contract shared by the server and Haxe client.
 *
 * `decode` admits an untrusted runtime value. `encode` revalidates a typed
 * value before exposing it to the JavaScript transport boundary.
 */
export declare interface RpcSchema<T> {
	decode(raw: unknown): Outcome<T, RpcValidationFailure>
	encode(value: T): Outcome<unknown, RpcValidationFailure>
}

//# sourceMappingURL=RpcSchema.d.ts.map
