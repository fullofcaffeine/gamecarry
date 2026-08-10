import {SafeRpcRecord} from "../../../cloud/rpc/schema/SafeRpcRecord.js"
import {AuthenticationState} from "../../AuthenticationState.js"
import {VerifiedPrincipalFactory} from "../../trusted/VerifiedPrincipalFactory.js"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcPropertyRead} from "../../../cloud/rpc/schema/SafeRpcRecord.js"

export function adoptRpcAuthentication(raw: unknown): AuthenticationState<string> | null {
	const state: Readonly<Record<string, unknown>> | null = SafeRpcRecord.fromUnknown(raw);
	if (state == null || !SafeRpcRecord.hasExactKeys(state, ["kind", "principal"])) {
		return null;
	};
	const _g: string | null = RpcAuthenticationBridge_Fields_.ownString(state, "kind");
	if (_g == null) {
		return null;
	} else {
		switch (_g) {
			case "anonymous": {
				const _g1: RpcPropertyRead = SafeRpcRecord.read(state, "principal");
				switch (_g1._hx_index) {
					case 0:case 1: {
						return null;
						break;
					}
					case 2: {
						const value: unknown = _g1.value;
						if (value == null) {
							return AuthenticationState.Anonymous;
						} else {
							return null;
						};
						break;
					}
					default: {
						throw "unreachable";
					}
				};
				break;
			}
			case "authenticated": {
				return RpcAuthenticationBridge_Fields_.authenticated(state);
				break;
			}
			default: {
				return null;
			}
		};
	};
}
export class RpcAuthenticationBridge_Fields_ {

	/**
	 * Admits the safe authentication state from a separately generated package.
	 *
	 * Genes gives each generated `Principal` class a nominal TypeScript identity.
	 * This boundary validates inert fields and reconstructs the local identity.
	 */
	static adoptRpcAuthentication(raw: unknown): AuthenticationState<string> | null;
	static adoptRpcAuthentication(): never {
		throw this;
	}
	static authenticated(state: Readonly<Record<string, unknown>>): AuthenticationState<string> | null {
		const principal: Readonly<Record<string, unknown>> | null = RpcAuthenticationBridge_Fields_.ownRecord(state, "principal");
		if (principal == null || !SafeRpcRecord.hasExactKeys(principal, ["id", "session"])) {
			return null;
		};
		const id: string | null = RpcAuthenticationBridge_Fields_.ownString(principal, "id");
		const session: Readonly<Record<string, unknown>> | null = RpcAuthenticationBridge_Fields_.ownRecord(principal, "session");
		if (id == null || id.length == 0 || id.length > 512 || session == null || !SafeRpcRecord.hasExactKeys(session, ["sessionId", "authenticatedAtMs", "expiresAtMs", "methods"])) {
			return null;
		};
		const sessionId: string | null = RpcAuthenticationBridge_Fields_.ownString(session, "sessionId");
		const authenticatedAtMs: number | null = RpcAuthenticationBridge_Fields_.ownFiniteNumber(session, "authenticatedAtMs");
		const expiresAtMs: number | null = RpcAuthenticationBridge_Fields_.ownFiniteNumber(session, "expiresAtMs");
		const methods: unknown[] | null = RpcAuthenticationBridge_Fields_.ownArray(session, "methods");
		if (sessionId == null || sessionId.length == 0 || sessionId.length > 512 || authenticatedAtMs == null || Register.unsafeCast<number>(authenticatedAtMs) < 0 || expiresAtMs == null || Register.unsafeCast<number>(expiresAtMs) <= Register.unsafeCast<number>(authenticatedAtMs) || methods == null || methods.length != 0) {
			return null;
		};
		return Register.unsafeCast<AuthenticationState<string> | null>(VerifiedPrincipalFactory.authenticated(id, {"sessionId": sessionId, "authenticatedAtMs": authenticatedAtMs, "expiresAtMs": expiresAtMs, "methods": []}));
	}
	static ownRecord(object: Readonly<Record<string, unknown>>, name: string): Readonly<Record<string, unknown>> | null {
		const _g_1: RpcPropertyRead = SafeRpcRecord.read(object, name);
		switch (_g_1._hx_index) {
			case 0:case 1: {
				return null;
				break;
			}
			case 2: {
				const value: unknown = _g_1.value;
				return SafeRpcRecord.fromUnknown(value);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static ownString(object: Readonly<Record<string, unknown>>, name: string): string | null {
		const _g_2: RpcPropertyRead = SafeRpcRecord.read(object, name);
		switch (_g_2._hx_index) {
			case 0:case 1: {
				return null;
				break;
			}
			case 2: {
				const value: unknown = _g_2.value;
				return UnknownNarrow.string(value);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static ownFiniteNumber(object: Readonly<Record<string, unknown>>, name: string): number | null {
		const _g_3: RpcPropertyRead = SafeRpcRecord.read(object, name);
		switch (_g_3._hx_index) {
			case 0:case 1: {
				return null;
				break;
			}
			case 2: {
				const value: unknown = _g_3.value;
				return UnknownNarrow.finiteNumber(value);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static ownArray(object: Readonly<Record<string, unknown>>, name: string): unknown[] | null {
		let source: readonly unknown[] | null;
		const _g_4: RpcPropertyRead = SafeRpcRecord.read(object, name);
		switch (_g_4._hx_index) {
			case 0:case 1: {
				source = null;
				break;
			}
			case 2: {
				const value: unknown = _g_4.value;
				source = UnknownNarrow.array(value);
				break;
			}
		};
		if (source == null) {
			return null;
		};
		let length: number | null;
		const _g1_1: RpcPropertyRead = SafeRpcRecord.readOwn(source, "length");
		switch (_g1_1._hx_index) {
			case 0:case 1: {
				length = null;
				break;
			}
			case 2: {
				const value1: unknown = _g1_1.value;
				length = UnknownNarrow.int32(value1);
				break;
			}
		};
		if (length == 0) {
			return [];
		} else {
			return null;
		};
	}
	static get __name__(): string {
		return "gamecarry.auth.adapter.rpc._RpcAuthenticationBridge.RpcAuthenticationBridge_Fields_"
	}
	get __class__(): Function {
		return RpcAuthenticationBridge_Fields_
	}
}
RpcAuthenticationBridge_Fields_.adoptRpcAuthentication = adoptRpcAuthentication;
Register.setHxClass("gamecarry.auth.adapter.rpc._RpcAuthenticationBridge.RpcAuthenticationBridge_Fields_", RpcAuthenticationBridge_Fields_);


export const authenticated = RpcAuthenticationBridge_Fields_.authenticated
export const ownRecord = RpcAuthenticationBridge_Fields_.ownRecord
export const ownString = RpcAuthenticationBridge_Fields_.ownString
export const ownFiniteNumber = RpcAuthenticationBridge_Fields_.ownFiniteNumber
export const ownArray = RpcAuthenticationBridge_Fields_.ownArray

//# sourceMappingURL=RpcAuthenticationBridge.ts.map