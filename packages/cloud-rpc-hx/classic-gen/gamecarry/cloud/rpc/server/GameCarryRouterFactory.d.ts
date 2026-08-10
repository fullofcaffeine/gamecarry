import {TrpcParser} from "../trpc/TrpcServer.js"
import {GameCarryProcedureDef, GameCarryAsyncHandler, GameCarryHandlerOptions, GameCarryRpcFailureReporter, GameCarryRpcHandlers, GameCarryRpcRuntimeOptions, GameCarryRpcContext, GameCarryRouterRecord} from "./GameCarryRpcTypes.js"
import {RpcSchema} from "../RpcSchema.js"

export declare class GameCarryRouterRuntime {
	static inputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value>
	static outputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value>
	static invoke<Input, Output>(procedure: GameCarryProcedureDef<Input, Output>, handler: GameCarryAsyncHandler<Input, Output>, options: GameCarryHandlerOptions<Input>, reportFailure: GameCarryRpcFailureReporter): globalThis.Promise<Output>
}

export const createGameCarryRouter: (handlers: GameCarryRpcHandlers, options: GameCarryRpcRuntimeOptions) => import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, GameCarryRouterRecord>

//# sourceMappingURL=GameCarryRouterFactory.d.ts.map