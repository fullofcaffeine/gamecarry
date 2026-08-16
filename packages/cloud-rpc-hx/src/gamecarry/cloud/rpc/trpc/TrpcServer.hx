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

@:ts.type("import('@trpc/server').TRPC_ERROR_CODE_KEY")
enum abstract TrpcErrorCode(String) to String {
  final ParseError = "PARSE_ERROR";
  final BadRequest = "BAD_REQUEST";
  final InternalServerError = "INTERNAL_SERVER_ERROR";
  final NotImplemented = "NOT_IMPLEMENTED";
  final BadGateway = "BAD_GATEWAY";
  final ServiceUnavailable = "SERVICE_UNAVAILABLE";
  final GatewayTimeout = "GATEWAY_TIMEOUT";
  final Unauthorized = "UNAUTHORIZED";
  final PaymentRequired = "PAYMENT_REQUIRED";
  final Forbidden = "FORBIDDEN";
  final NotFound = "NOT_FOUND";
  final MethodNotSupported = "METHOD_NOT_SUPPORTED";
  final Timeout = "TIMEOUT";
  final Conflict = "CONFLICT";
  final PreconditionFailed = "PRECONDITION_FAILED";
  final PayloadTooLarge = "PAYLOAD_TOO_LARGE";
  final UnsupportedMediaType = "UNSUPPORTED_MEDIA_TYPE";
  final UnprocessableContent = "UNPROCESSABLE_CONTENT";
  final TooManyRequests = "TOO_MANY_REQUESTS";
  final ClientClosedRequest = "CLIENT_CLOSED_REQUEST";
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
  final cause:Undefinable<Error>;
  function new(options:TrpcErrorOptions);
}

/** Public default error data supplied to a tRPC error formatter. */
typedef TrpcDefaultErrorData = {
  final code:TrpcErrorCode;
  final httpStatus:Int;
  final path:Undefinable<String>;
  final stack:Undefinable<String>;
}

/** Public default error shape supplied to a tRPC error formatter. */
@:ts.type("import('@trpc/server').TRPCDefaultErrorShape")
extern class TrpcDefaultErrorShape {
  final message:String;
  final code:TrpcErrorCodeNumber;
  final data:TrpcDefaultErrorData;
}

@:ts.type("import('@trpc/server').TRPC_ERROR_CODE_NUMBER")
extern class TrpcErrorCodeNumber {}

typedef TrpcErrorFormatterOptions<Context> = {
  final error:TrpcError;
  final type:TrpcProcedureType;
  final path:Undefinable<String>;
  final input:Unknown;
  final ctx:Undefinable<Context>;
  final shape:TrpcDefaultErrorShape;
}

@:ts.type("import('@trpc/server').TRPCProcedureType | 'unknown'")
enum abstract TrpcProcedureType(String) to String {
  final Query = "query";
  final Mutation = "mutation";
  final Subscription = "subscription";
  final Unknown = "unknown";
}

typedef TrpcErrorFormatter<Context, ErrorShape> =
  TrpcErrorFormatterOptions<Context>->ErrorShape;

typedef TrpcRootOptions<Context, ErrorShape> = {
  final errorFormatter:TrpcErrorFormatter<Context, ErrorShape>;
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

@:ts.type("{ readonly ctx: $0; readonly meta: object; readonly errorShape: $1; readonly transformer: false }")
extern class TrpcRootTypes<Context, ErrorShape> {}

@:ts.type("import('@trpc/server').TRPCQueryProcedure<{ meta: object; input: $0; output: $1 }>")
extern class TrpcQueryProcedure<Input, Output> {}

@:ts.type("import('@trpc/server').TRPCMutationProcedure<{ meta: object; input: $0; output: $1 }>")
extern class TrpcMutationProcedure<Input, Output> {}

@:ts.type("import('@trpc/server').TRPCBuiltRouter<$0, $1>")
extern class TrpcBuiltRouter<Root, Record> {}

@:ts.type("ReturnType<typeof import('@trpc/server').initTRPC.context<$0>>")
extern class TrpcContextBuilder<Context> {
  @:overload(function<ErrorShape>(options:TrpcRootOptions<Context, ErrorShape>):
    TrpcRoot<Context, ErrorShape> {})
  function create():TrpcRoot<Context, TrpcDefaultErrorShape>;
}

@:ts.type("import('@trpc/server').TRPCRootObject<$0, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<$0, $1> }, { ctx: $0; meta: object; errorShape: $1; transformer: false }>")
extern class TrpcRoot<Context, ErrorShape> {
  final procedure:TrpcProcedureBuilder<Context>;

  @:ts.explicitTypeArguments
  function middleware<ContextOverride>(
    callback:TrpcMiddlewareFunction<Context, ContextOverride>
  ):TrpcMiddlewareBuilder<Context, ContextOverride>;

  function router<Input, Record>(input:Input):
    TrpcBuiltRouter<TrpcRootTypes<Context, ErrorShape>, Record>;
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
