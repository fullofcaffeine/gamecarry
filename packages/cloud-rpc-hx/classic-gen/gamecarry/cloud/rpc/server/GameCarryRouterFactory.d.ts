import {TrpcErrorFormatterOptions, TrpcParser} from "../trpc/TrpcServer.js"
import {GameCarryRpcContext, GameCarryRpcAccessRule, GameCarryPublicRpcContext, GameCarryAuthenticatedRpcContext, GameCarryRpcFailureReporter, GameCarryAuthorizedRpcContext, GameCarryRpcErrorShape, GameCarryProcedureDef, GameCarryAsyncHandler, GameCarryHandlerOptions, GameCarryRpcFailureReport, GameCarryRpcHandlers, GameCarryRpcRuntimeOptions, GameCarryRouterRecord} from "./GameCarryRpcTypes.js"
import {RpcSchema} from "../RpcSchema.js"
import {GameCarryPermission} from "../../../auth/gamecarry/GameCarryPermission.js"
import {PermissionPolicy} from "../../../auth/PermissionPolicy.js"
import {TRPCError} from "@trpc/server"

/**
 * Builds the three access forms without changing product resource policy.
 */
export declare class GameCarryAccessMiddleware {
	static publicProcedure<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, access: GameCarryRpcAccessRule): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryPublicRpcContext, unknown>
	static authenticatedProcedure<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, access: GameCarryRpcAccessRule): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthenticatedRpcContext, unknown>
	static requires<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, procedure: string, access: GameCarryRpcAccessRule, policy: PermissionPolicy<string, GameCarryPermission>, reportFailure: GameCarryRpcFailureReporter): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthorizedRpcContext, unknown>
}

export declare class GameCarryRouterRuntime {
	static formatError(options: TrpcErrorFormatterOptions<GameCarryRpcContext>): GameCarryRpcErrorShape
	static inputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value>
	static outputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value>
	static invoke<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, handler: GameCarryAsyncHandler<Input, Output, HandlerContext>, options: GameCarryHandlerOptions<Input, HandlerContext>, requestId: string, reportFailure: GameCarryRpcFailureReporter): globalThis.Promise<Output>
	static isAborted(signal: globalThis.AbortSignal | undefined): boolean
	static cancelledError(): TRPCError
	static internalError(): TRPCError
	static reportSafely(reporter: GameCarryRpcFailureReporter, report: GameCarryRpcFailureReport): void
}

export const createGameCarryRouter: (handlers: GameCarryRpcHandlers, options: GameCarryRpcRuntimeOptions) => import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>

//# sourceMappingURL=GameCarryRouterFactory.d.ts.map
