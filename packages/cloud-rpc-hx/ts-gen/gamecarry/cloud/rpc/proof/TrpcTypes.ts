import {Register} from "../../../../genes/Register.js"

export type RpcContext = {
	requestId: string
}

export type CatalogProbeOutput = {
	requestId: string,
	value: string
}

export type DeleteProbeOutput = {
	accepted: boolean,
	requestId: string
}

export type ProofRootTypes = { readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }

export type ArchiveProcedureRecord = {
	catalog: import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: string; output: CatalogProbeOutput }>,
	delete: import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: number; output: DeleteProbeOutput }>
}

export type ArchiveRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ArchiveProcedureRecord>

export type ProofRouterRecord = {
	archive: ArchiveProcedureRecord
}

export type ProofAppRouter = import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>

export type ResolverOptions<C, I> = {
	ctx: C,
	input: I
}

export type Resolver<C, I, O> = ((arg0: ResolverOptions<C, I>) => O)

export type Parser<I> = ((arg0: unknown) => I)

//# sourceMappingURL=TrpcTypes.ts.map