import {Outcome} from "../../../../tink/core/Outcome.js"
import {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {RpcSchema} from "../RpcSchema.js"
import {GameCarryPermission} from "../../../auth/gamecarry/GameCarryPermission.js"
import {Principal} from "../../../auth/Principal.js"
import {PermissionPolicy} from "../../../auth/PermissionPolicy.js"
import {AuthenticationState} from "../../../auth/AuthenticationState.js"

export declare class GameCarryRpcAccess {
	static publicProcedure(): GameCarryRpcAccessRule
	static authenticatedProcedure(): GameCarryRpcAccessRule
	static requires(permission: GameCarryPermission): GameCarryRpcAccessRule
}

/**
 * Closed runtime rules behind the typed access declaration.
 */
export declare namespace GameCarryRpcAccessRule {
	export type Requires = {_hx_index: 2, permission: GameCarryPermission, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Requires: (permission: GameCarryPermission) => GameCarryRpcAccessRule
	export type Public = {_hx_index: 0, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Public: Public
	export type Authenticated = {_hx_index: 1, __enum__: "gamecarry.cloud.rpc.server.GameCarryRpcAccessRule"}
	export const Authenticated: Authenticated
}

/**
 * Closed runtime rules behind the typed access declaration.
 */
export declare type GameCarryRpcAccessRule =
	| GameCarryRpcAccessRule.Requires
	| GameCarryRpcAccessRule.Public
	| GameCarryRpcAccessRule.Authenticated

/**
 * Safe product facts added to every tRPC error response.
 */
export type GameCarryRpcErrorExtension = {
	application: RpcApplicationError | null,
	formatVersion: 'gamecarry.rpc-call-error@1',
	procedure: string | null,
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
	businessErrorSet: string,
	id: string,
	input: RpcSchema<Input>,
	kind: string,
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
	phase: string,
	procedure: string,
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

//# sourceMappingURL=GameCarryRpcTypes.d.ts.map
