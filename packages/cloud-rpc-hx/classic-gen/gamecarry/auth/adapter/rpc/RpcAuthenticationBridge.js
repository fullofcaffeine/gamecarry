import {SafeRpcRecord} from "../../../cloud/rpc/schema/SafeRpcRecord.js"
import {AuthenticationState} from "../../AuthenticationState.js"
import {VerifiedPrincipalFactory} from "../../trusted/VerifiedPrincipalFactory.js"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Admits the safe authentication state from a separately generated package.
 *
 * Genes gives each generated `Principal` class a nominal TypeScript identity.
 * This boundary validates inert fields and reconstructs the local identity.
 */
export function adoptRpcAuthentication(raw) {
	const state = SafeRpcRecord.fromUnknown(raw);
	if (state == null || !SafeRpcRecord.hasExactKeys(state, ["kind", "principal"])) {
		return null;
	};
	const _g = RpcAuthenticationBridge_Fields_.ownString(state, "kind");
	if (_g == null) {
		return null;
	} else {
		switch (_g) {
			case "anonymous":
				const _g1 = SafeRpcRecord.read(state, "principal");
				switch (_g1._hx_index) {
					case 0:case 1:
						return null;
						break
					case 2:
						const value = _g1.value;
						if (value == null) {
							return AuthenticationState.Anonymous;
						} else {
							return null;
						};
						break
				};
				break
			case "authenticated":
				return RpcAuthenticationBridge_Fields_.authenticated(state);
				break
			default:
			return null;
		};
	};
}
export const RpcAuthenticationBridge_Fields_ = class RpcAuthenticationBridge_Fields_ {
	static adoptRpcAuthentication() {
		throw this
	}
	static authenticated(state) {
		const principal = RpcAuthenticationBridge_Fields_.ownRecord(state, "principal");
		if (principal == null || !SafeRpcRecord.hasExactKeys(principal, ["id", "session"])) {
			return null;
		};
		const id = RpcAuthenticationBridge_Fields_.ownString(principal, "id");
		const session = RpcAuthenticationBridge_Fields_.ownRecord(principal, "session");
		if (id == null || id.length == 0 || id.length > 512 || session == null || !SafeRpcRecord.hasExactKeys(session, ["sessionId", "authenticatedAtMs", "expiresAtMs", "methods"])) {
			return null;
		};
		const sessionId = RpcAuthenticationBridge_Fields_.ownString(session, "sessionId");
		const authenticatedAtMs = RpcAuthenticationBridge_Fields_.ownFiniteNumber(session, "authenticatedAtMs");
		const expiresAtMs = RpcAuthenticationBridge_Fields_.ownFiniteNumber(session, "expiresAtMs");
		const methods = RpcAuthenticationBridge_Fields_.ownArray(session, "methods");
		if (sessionId == null || sessionId.length == 0 || sessionId.length > 512 || authenticatedAtMs == null || authenticatedAtMs < 0 || expiresAtMs == null || expiresAtMs <= authenticatedAtMs || methods == null || methods.length != 0) {
			return null;
		};
		return VerifiedPrincipalFactory.authenticated(id, {"sessionId": sessionId, "authenticatedAtMs": authenticatedAtMs, "expiresAtMs": expiresAtMs, "methods": []});
	}
	static ownRecord(object, name) {
		const _g = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0:case 1:
				return null;
				break
			case 2:
				const value = _g.value;
				return SafeRpcRecord.fromUnknown(value);
				break
		};
	}
	static ownString(object, name) {
		const _g = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0:case 1:
				return null;
				break
			case 2:
				const value = _g.value;
				return UnknownNarrow.string(value);
				break
		};
	}
	static ownFiniteNumber(object, name) {
		const _g = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0:case 1:
				return null;
				break
			case 2:
				const value = _g.value;
				return UnknownNarrow.finiteNumber(value);
				break
		};
	}
	static ownArray(object, name) {
		let source;
		const _g = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0:case 1:
				source = null;
				break
			case 2:
				const value = _g.value;
				source = UnknownNarrow.array(value);
				break
		};
		if (source == null) {
			return null;
		};
		let length;
		const _g1 = SafeRpcRecord.readOwn(source, "length");
		switch (_g1._hx_index) {
			case 0:case 1:
				length = null;
				break
			case 2:
				const value1 = _g1.value;
				length = UnknownNarrow.int32(value1);
				break
		};
		if (length == 0) {
			return [];
		} else {
			return null;
		};
	}
	static get __name__() {
		return "gamecarry.auth.adapter.rpc._RpcAuthenticationBridge.RpcAuthenticationBridge_Fields_"
	}
	get __class__() {
		return RpcAuthenticationBridge_Fields_
	}
}
RpcAuthenticationBridge_Fields_.adoptRpcAuthentication = adoptRpcAuthentication
Register.hxClasses()["gamecarry.auth.adapter.rpc._RpcAuthenticationBridge.RpcAuthenticationBridge_Fields_"] = RpcAuthenticationBridge_Fields_


export const authenticated = RpcAuthenticationBridge_Fields_.authenticated
export const ownRecord = RpcAuthenticationBridge_Fields_.ownRecord
export const ownString = RpcAuthenticationBridge_Fields_.ownString
export const ownFiniteNumber = RpcAuthenticationBridge_Fields_.ownFiniteNumber
export const ownArray = RpcAuthenticationBridge_Fields_.ownArray

//# sourceMappingURL=RpcAuthenticationBridge.js.map
