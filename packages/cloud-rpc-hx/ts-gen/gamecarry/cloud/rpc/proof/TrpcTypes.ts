import {Register} from "../../../../genes/Register.js"

export type RpcContext = {
	principal: string | null,
	requestId: string
}

export type ProtectedRpcContext = {
	principal: string,
	requestId: string
}

export type ProofRootTypes = { readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }

export type ArchiveProcedureRecord = {
	catalog: import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: string; output: string }>,
	delete: import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: number; output: boolean }>
}

export type ArchiveRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ArchiveProcedureRecord>

export type ProofRouterRecord = {
	archive: ArchiveProcedureRecord
}

export type ProofAppRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>

//# sourceMappingURL=TrpcTypes.ts.map
