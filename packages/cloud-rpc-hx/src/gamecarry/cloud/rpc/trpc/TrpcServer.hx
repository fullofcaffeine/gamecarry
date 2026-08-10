package gamecarry.cloud.rpc.trpc;

import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import genes.ts.Undefinable;
import genes.ts.Unknown;
import js.lib.Error;

/**
 * Narrow public `@trpc/server` surface required by the GameCarry proof.
 *
 * Haxe owns the callable contracts below. `@:ts.type` projects only canonical
 * public tRPC types into TypeScript and classic declarations; it introduces no
 * runtime wrapper and never imports tRPC's private implementation modules.
 */

@:ts.type("'BAD_REQUEST' | 'UNAUTHORIZED' | 'FORBIDDEN' | 'NOT_FOUND' | 'CONFLICT' | 'PRECONDITION_FAILED' | 'SERVICE_UNAVAILABLE' | 'CLIENT_CLOSED_REQUEST' | 'INTERNAL_SERVER_ERROR'")
enum abstract TrpcErrorCode(String) to String {
  final BadRequest = "BAD_REQUEST";
  final Unauthorized = "UNAUTHORIZED";
  final Forbidden = "FORBIDDEN";
  final NotFound = "NOT_FOUND";
  final Conflict = "CONFLICT";
  final PreconditionFailed = "PRECONDITION_FAILED";
  final ServiceUnavailable = "SERVICE_UNAVAILABLE";
  final ClientClosedRequest = "CLIENT_CLOSED_REQUEST";
  final InternalServerError = "INTERNAL_SERVER_ERROR";
}

typedef TrpcErrorOptions = {
  final code:TrpcErrorCode;

  @:ts.optional
  final ?message:String;

  @:ts.optional
  final ?cause:Unknown;
}

@:jsRequire("@trpc/server", "TRPCError")
extern class TrpcError extends Error {
  final code:TrpcErrorCode;
  function new(options:TrpcErrorOptions);
}

typedef TrpcParser<Value> = Unknown->Value;

typedef TrpcResolverOptions<Context, Input> = {
  final ctx:Context;
  final input:Input;
  final path:String;
  final signal:Undefinable<TrpcAbortSignal>;
}

typedef TrpcResolver<Context, Input, Output> =
  TrpcResolverOptions<Context, Input>->Output;

typedef TrpcAsyncResolver<Context, Input, Output> =
  TrpcResolverOptions<Context, Input>->js.lib.Promise<Output>;

/** Exact promise returned by one public tRPC middleware function. */
@:ts.type("ReturnType<import('@trpc/server').TRPCMiddlewareFunction<$0, object, object, $1, unknown>>")
extern class TrpcMiddlewarePromise<Context, ContextOverride> {}

/** Exact overloaded `next` callable exposed to a tRPC middleware. */
@:ts.type("Parameters<import('@trpc/server').TRPCMiddlewareFunction<$0, object, object, $1, unknown>>[0]['next']")
extern class TrpcMiddlewareNext<Context, ContextOverride> {
  @:selfCall
  function invoke(options:{final ctx:ContextOverride;}):
    TrpcMiddlewarePromise<Context, ContextOverride>;
}

typedef TrpcMiddlewareOptions<Context, ContextOverride> = {
  final ctx:Context;
  final input:Unknown;
  final path:String;
  final signal:Undefinable<TrpcAbortSignal>;
  final next:TrpcMiddlewareNext<Context, ContextOverride>;
}

typedef TrpcMiddlewareCallback<Context, ContextOverride> =
  TrpcMiddlewareOptions<Context, ContextOverride>->
  TrpcMiddlewarePromise<Context, ContextOverride>;

/**
 * Function-backed Haxe view of tRPC's public middleware callable.
 *
 * The `from` conversion lets ordinary typed Haxe lambdas satisfy the boundary;
 * the TypeScript projection preserves the official generic function identity.
 */
@:ts.type("import('@trpc/server').TRPCMiddlewareFunction<$0, object, object, $1, unknown>")
abstract TrpcMiddlewareFunction<Context, ContextOverride>(
    TrpcMiddlewareCallback<Context, ContextOverride>)
  from TrpcMiddlewareCallback<Context, ContextOverride> {}

@:ts.type("import('@trpc/server').TRPCMiddlewareBuilder<$0, object, $1, unknown>")
extern class TrpcMiddlewareBuilder<Context, ContextOverride> {}

@:ts.type("{ readonly ctx: $0; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }")
extern class TrpcRootTypes<Context> {}

@:ts.type("import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: $0; output: $1 }>")
extern class TrpcQueryProcedure<Input, Output> {}

@:ts.type("import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: $0; output: $1 }>")
extern class TrpcMutationProcedure<Input, Output> {}

@:ts.type("import('@trpc/server').TRPCBuiltRouter<$0, $1>")
extern class TrpcBuiltRouter<Root, Record> {}

@:ts.type("ReturnType<typeof import('@trpc/server').initTRPC.context<$0>>")
extern class TrpcContextBuilder<Context> {
  function create():TrpcRoot<Context>;
}

@:ts.type("ReturnType<ReturnType<typeof import('@trpc/server').initTRPC.context<$0>>['create']>")
extern class TrpcRoot<Context> {
  final procedure:TrpcProcedureBuilder<Context>;

  @:ts.explicitTypeArguments
  function middleware<ContextOverride>(
    callback:TrpcMiddlewareFunction<Context, ContextOverride>
  ):TrpcMiddlewareBuilder<Context, ContextOverride>;

  function router<Input, Record>(input:Input):
    TrpcBuiltRouter<TrpcRootTypes<Context>, Record>;
}

extern class TrpcProcedureBuilder<Context> {
  function use<ContextOverride>(
    middleware:TrpcMiddlewareBuilder<Context, ContextOverride>
  ):TrpcProcedureBuilder<ContextOverride>;

  function input<Input>(parser:TrpcParser<Input>):
    TrpcInputProcedureBuilder<Context, Input>;

  function output<Output>(parser:TrpcParser<Output>):
    TrpcOutputProcedureBuilder<Context, Output>;
}

extern class TrpcInputProcedureBuilder<Context, Input> {
  function output<Output>(parser:TrpcParser<Output>):
    TrpcInputOutputProcedureBuilder<Context, Input, Output>;

  @:overload(function<Output>(resolver:TrpcAsyncResolver<Context, Input, Output>):
    TrpcQueryProcedure<Input, Output> {})
  function query<Output>(resolver:TrpcResolver<Context, Input, Output>):
    TrpcQueryProcedure<Input, Output>;

  @:overload(function<Output>(resolver:TrpcAsyncResolver<Context, Input, Output>):
    TrpcMutationProcedure<Input, Output> {})
  function mutation<Output>(resolver:TrpcResolver<Context, Input, Output>):
    TrpcMutationProcedure<Input, Output>;
}

extern class TrpcOutputProcedureBuilder<Context, Output> {
  function input<Input>(parser:TrpcParser<Input>):
    TrpcInputOutputProcedureBuilder<Context, Input, Output>;
}

extern class TrpcInputOutputProcedureBuilder<Context, Input, Output> {
  @:overload(function(resolver:TrpcAsyncResolver<Context, Input, Output>):
    TrpcQueryProcedure<Input, Output> {})
  function query(resolver:TrpcResolver<Context, Input, Output>):
    TrpcQueryProcedure<Input, Output>;

  @:overload(function(resolver:TrpcAsyncResolver<Context, Input, Output>):
    TrpcMutationProcedure<Input, Output> {})
  function mutation(resolver:TrpcResolver<Context, Input, Output>):
    TrpcMutationProcedure<Input, Output>;
}

@:jsRequire("@trpc/server", "initTRPC")
extern class TrpcServerBindings {
  @:ts.explicitTypeArguments
  static function context<Context>():TrpcContextBuilder<Context>;
}
