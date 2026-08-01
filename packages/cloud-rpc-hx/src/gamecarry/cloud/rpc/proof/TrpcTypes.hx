package gamecarry.cloud.rpc.proof;

import genes.ts.Unknown;

typedef RpcContext = {
  final requestId:String;
}

typedef CatalogProbeOutput = {
  final value:String;
  final requestId:String;
}

typedef DeleteProbeOutput = {
  final accepted:Bool;
  final requestId:String;
}

@:ts.type("{ readonly ctx: $0; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }")
extern class HxRootTypes<C> {}

@:ts.type("import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: $0; output: $1 }>")
extern class HxQueryProcedure<I, O> {}

@:ts.type("import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: $0; output: $1 }>")
extern class HxMutationProcedure<I, O> {}

@:ts.type("import('@trpc/server').TRPCBuiltRouter<$0, $1>")
extern class HxBuiltRouter<TRoot, TRecord> {}

typedef ProofRootTypes = HxRootTypes<RpcContext>;

typedef ArchiveProcedureRecord = {
  final catalog:HxQueryProcedure<String, CatalogProbeOutput>;
  final delete:HxMutationProcedure<Int, DeleteProbeOutput>;
}

typedef ArchiveRouter = HxBuiltRouter<ProofRootTypes, ArchiveProcedureRecord>;

typedef ProofRouterRecord = {
  final archive:ArchiveProcedureRecord;
}

typedef ProofAppRouter = HxBuiltRouter<ProofRootTypes, ProofRouterRecord>;

typedef ResolverOptions<C, I> = {
  final ctx:C;
  final input:I;
}

typedef Resolver<C, I, O> = ResolverOptions<C, I>->O;
typedef Parser<I> = Unknown->I;

@:ts.type("ReturnType<typeof import('@trpc/server').initTRPC.context<$0>>")
extern class TrpcContextBuilder<C> {
  function create():TrpcRoot<C>;
}

@:ts.type("ReturnType<ReturnType<typeof import('@trpc/server').initTRPC.context<$0>>['create']>")
extern class TrpcRoot<C> {
  final procedure:TrpcProcedureBuilder<C>;

  function router<TInput, TRecord>(input:TInput):HxBuiltRouter<HxRootTypes<C>, TRecord>;
}

extern class TrpcProcedureBuilder<C> {
  function input<I>(parser:Parser<I>):TrpcInputProcedureBuilder<C, I>;
}

extern class TrpcInputProcedureBuilder<C, I> {
  function query<O>(resolver:Resolver<C, I, O>):HxQueryProcedure<I, O>;
  function mutation<O>(resolver:Resolver<C, I, O>):HxMutationProcedure<I, O>;
}

@:jsRequire("@trpc/server", "initTRPC")
extern class TrpcInit {
  @:ts.explicitTypeArguments
  static function context<C>():TrpcContextBuilder<C>;
}
