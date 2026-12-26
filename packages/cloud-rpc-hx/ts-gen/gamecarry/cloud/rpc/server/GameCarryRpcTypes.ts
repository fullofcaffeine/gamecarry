import {Register} from "../../../../genes/Register.js"
import type {GameCarryPermission} from "../../../auth/gamecarry/GameCarryPermission.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {Principal} from "../../../auth/Principal.js"
import type {RpcSchema} from "../RpcSchema.js"
import type {AuthenticationState} from "../../../auth/AuthenticationState.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import type {PermissionPolicy} from "../../../auth/PermissionPolicy.js"

export class GameCarryRpcAccess {
	static publicProcedure(): GameCarryRpcAccessRule {
		const this1: GameCarryRpcAccessRule = GameCarryRpcAccessRule.Public;
		return this1;
	}
	static authenticatedProcedure(): GameCarryRpcAccessRule {
		const this1: GameCarryRpcAccessRule = GameCarryRpcAccessRule.Authenticated;
		return this1;
	}
	static requires(permission: GameCarryPermission): GameCarryRpcAccessRule {
		const this1: GameCarryRpcAccessRule = GameCarryRpcAccessRule.Requires(permission);
		return this1;
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.server._GameCarryRpcTypes.GameCarryRpcAccess_Impl_"
	}
	get __class__(): Function {
		return GameCarryRpcAccess
	}
}
Register.setHxClass("gamecarry.cloud.rpc.server._GameCarryRpcTypes.GameCarryRpcAccess", GameCarryRpcAccess);

/**
 * Closed runtime rules behind the typed access declaration.
 */
export declare namespace GameCarryRpcAccessRule {
	export const __ename__: string;
	export type Public = {_hx_index: 0, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Public: Public;
	export type Authenticated = {_hx_index: 1, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Authenticated: Authenticated;
	export type Requires = {_hx_index: 2, permission: GameCarryPermission, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Requires: (permission: GameCarryPermission) => GameCarryRpcAccessRule;
	export type __Construct = typeof Public | typeof Authenticated | typeof Requires;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Public | typeof Authenticated;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Closed runtime rules behind the typed access declaration.
 */
export type GameCarryRpcAccessRule =
	| GameCarryRpcAccessRule.Public
	| GameCarryRpcAccessRule.Authenticated
	| GameCarryRpcAccessRule.Requires
export function GameCarryRpcAccessRule() {}

Register.setHxEnum("gamecarry.cloud.rpc.server.GameCarryRpcAccessRule", GameCarryRpcAccessRule);

Object.assign(GameCarryRpcAccessRule, {
	__ename__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule",
	Public: {_hx_name: "Public", _hx_index: 0, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"},
	Authenticated: {_hx_name: "Authenticated", _hx_index: 1, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"},
	Requires: Object.assign((permission: GameCarryPermission) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule", "permission": permission}), {_hx_name: "Requires", __params__: ["permission"]})
});

Object.assign(GameCarryRpcAccessRule, {
	__constructs__: [GameCarryRpcAccessRule.Public, GameCarryRpcAccessRule.Authenticated, GameCarryRpcAccessRule.Requires],
	__empty_constructs__: [GameCarryRpcAccessRule.Public, GameCarryRpcAccessRule.Authenticated]
});

/**
 * Safe product facts added to every tRPC error response.
 */
export type GameCarryRpcErrorExtension = {
	application: RpcApplicationError | null,
	formatVersion: 'gamecarry.rpc-call-error@1',
	procedure: "archive.catalog" | "archive.delete" | null,
	requestId: string | null
}

/**
 * tRPC's public error data with one bounded GameCarry extension.
 */
export type GameCarryRpcErrorData = {
	code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
	gamecarry: GameCarryRpcErrorExtension,
	httpStatus: number,
	path: string | undefined
}

/**
 * Exact error shape inferred by the official native tRPC client.
 */
export type GameCarryRpcErrorShape = {
	code: import('@trpc/server').TRPC_ERROR_CODE_NUMBER,
	data: GameCarryRpcErrorData,
	message: string
}

/**
 * Haxe-owned description shared by server construction and the later client.
 *
 * It contains no transport callback or native tRPC value. The schema and
 * error set are the complete runtime contract for one product procedure.
 */
export type GameCarryPublicRpcContext = {
	requestId: string
}

/**
 * Context visible only after authentication middleware succeeds.
 */
export type GameCarryAuthenticatedRpcContext = {
	principal: Principal<string>,
	requestId: string
}

/**
 * Context visible only after one exact operation permission is allowed.
 */
export type GameCarryAuthorizedRpcContext = {
	permission: GameCarryPermission,
	principal: Principal<string>,
	requestId: string
}

export type GameCarryProcedureDef<Input, Output, HandlerContext> = {
	access: GameCarryRpcAccessRule,
	businessErrorSet: "catalog" | "deleteArchive",
	id: "archive.catalog" | "archive.delete",
	input: RpcSchema<Input>,
	kind: "mutation" | "query",
	output: RpcSchema<Output>
}

export type GameCarryRpcContext = {
	authentication: AuthenticationState<string>,
	requestId: string
}

export type GameCarryHandlerOptions<Input, HandlerContext> = {
	ctx: HandlerContext,
	input: Input,
	signal: globalThis.AbortSignal | undefined
}

export type GameCarryAsyncHandler<Input, Output, HandlerContext> = ((arg0: GameCarryHandlerOptions<Input, HandlerContext>) => globalThis.Promise<Outcome<Output, RpcApplicationError>>)

export type GameCarryRpcHandlers = {
	catalog: GameCarryAsyncHandler<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext>,
	deleteArchive: GameCarryAsyncHandler<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext>
}

/**
 * Redacted diagnostic facts. It cannot carry native error text or input.
 */
export type GameCarryRpcFailureReport = {
	phase: "authorizationPolicyFailed" | "handlerRejected" | "undeclaredApplicationError",
	procedure: "archive.catalog" | "archive.delete",
	requestId: string
}

export type GameCarryRpcFailureReporter = ((arg0: GameCarryRpcFailureReport) => void)

export type GameCarryRpcRuntimeOptions = {
	permissionPolicy: PermissionPolicy<string, GameCarryPermission>,
	reportFailure: GameCarryRpcFailureReporter
}

export type GameCarryArchiveProcedureRecord = {
	catalog: import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: CatalogInput; output: CatalogPage }>,
	delete: import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: DeleteArchiveInput; output: DeleteArchiveReceipt }>
}

export type GameCarryArchiveRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryArchiveProcedureRecord>

export type GameCarryRouterRecord = {
	archive: GameCarryArchiveProcedureRecord
}

export type GameCarryAppRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>

//# sourceMappingURL=GameCarryRpcTypes.ts.map
