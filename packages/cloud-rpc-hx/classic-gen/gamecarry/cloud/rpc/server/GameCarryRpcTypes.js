import {Register} from "../../../../genes/Register.js"

export const GameCarryRpcAccess = Register.hxClasses()["gamecarry.cloud.rpc.server._GameCarryRpcTypes.GameCarryRpcAccess"] =
class GameCarryRpcAccess {
	static publicProcedure() {
		const this1 = GameCarryRpcAccessRule.Public;
		return this1;
	}
	static authenticatedProcedure() {
		const this1 = GameCarryRpcAccessRule.Authenticated;
		return this1;
	}
	static requires(permission) {
		const this1 = GameCarryRpcAccessRule.Requires(permission);
		return this1;
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.server._GameCarryRpcTypes.GameCarryRpcAccess_Impl_"
	}
	get __class__() {
		return GameCarryRpcAccess
	}
}

/**
 * Closed runtime rules behind the typed access declaration.
 */
export const GameCarryRpcAccessRule =
Register.hxEnums()["gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"] =
{
	__ename__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule",
	Public: {_hx_name: "Public", _hx_index: 0, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"},
	Authenticated: {_hx_name: "Authenticated", _hx_index: 1, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"},
	Requires: Object.assign((permission) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule", "permission": permission}), {_hx_name: "Requires", __params__: ["permission"]})
}
GameCarryRpcAccessRule.__constructs__ = [GameCarryRpcAccessRule.Public, GameCarryRpcAccessRule.Authenticated, GameCarryRpcAccessRule.Requires]
GameCarryRpcAccessRule.__empty_constructs__ = [GameCarryRpcAccessRule.Public, GameCarryRpcAccessRule.Authenticated]

//# sourceMappingURL=GameCarryRpcTypes.js.map
