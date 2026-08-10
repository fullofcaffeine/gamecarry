import {Outcome} from "../../../../tink/core/Outcome.js"
import {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import {RpcSchema} from "../RpcSchema.js"
import {AuthenticationState} from "../../../auth/AuthenticationState.js"

/**
 * Haxe-owned description shared by server construction and the later client.
 *
 * It contains no transport callback or native tRPC value. The schema and
 * error set are the complete runtime contract for one product procedure.
 */
export type GameCarryProcedureDef<Input, Output> = {
	access: string,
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

/**
 * Context visible only after authentication middleware succeeds.
 */
export type GameCarryAuthenticatedRpcContext = {
	principalId: string,
	requestId: string
}

export type GameCarryHandlerOptions<Input> = {
	ctx: GameCarryAuthenticatedRpcContext,
	input: Input,
	signal: globalThis.AbortSignal | undefined
}

export type GameCarryAsyncHandler<Input, Output> = ((arg0: GameCarryHandlerOptions<Input>) => globalThis.Promise<Outcome<Output, RpcApplicationError>>)

export type GameCarryRpcHandlers = {
	catalog: GameCarryAsyncHandler<CatalogInput, CatalogPage>,
	deleteArchive: GameCarryAsyncHandler<DeleteArchiveInput, DeleteArchiveReceipt>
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
	reportFailure: GameCarryRpcFailureReporter
}

export type GameCarryArchiveProcedureRecord = {
	catalog: import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: CatalogInput; output: CatalogPage }>,
	delete: import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: DeleteArchiveInput; output: DeleteArchiveReceipt }>
}

export type GameCarryArchiveRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, GameCarryArchiveProcedureRecord>

export type GameCarryRouterRecord = {
	archive: GameCarryArchiveProcedureRecord
}

export type GameCarryAppRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, GameCarryRouterRecord>

//# sourceMappingURL=GameCarryRpcTypes.d.ts.map