import {Register} from "../../../../genes/Register.js"
import type {TRPCError} from "@trpc/server"

export type TrpcErrorOptions = {
	cause?: unknown,
	code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
	message?: string | undefined
}

/**
 * Public default error data supplied to a tRPC error formatter.
 */
export type TrpcDefaultErrorData = {
	code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
	httpStatus: number,
	path: string | undefined,
	stack: string | undefined
}

export type TrpcErrorFormatterOptions<Context> = {
	ctx: Context | undefined,
	error: TRPCError,
	input: unknown,
	path: string | undefined,
	shape: import('@trpc/server').TRPCDefaultErrorShape,
	type: import('@trpc/server').TRPCProcedureType | 'unknown'
}

export type TrpcErrorFormatter<Context, ErrorShape> = ((arg0: TrpcErrorFormatterOptions<Context>) => ErrorShape)

export type TrpcRootOptions<Context, ErrorShape> = {
	errorFormatter: TrpcErrorFormatter<Context, ErrorShape>
}

export type TrpcParser<Value> = ((arg0: unknown) => Value)

export type TrpcResolverOptions<Context, Input> = {
	ctx: Context,
	input: Input,
	path: string,
	signal: globalThis.AbortSignal | undefined
}

export type TrpcResolver<Context, Input, Output> = ((arg0: TrpcResolverOptions<Context, Input>) => Output)

export type TrpcAsyncResolver<Context, Input, Output> = ((arg0: TrpcResolverOptions<Context, Input>) => globalThis.Promise<Output>)

export type TrpcMiddlewareOptions<Context, ContextOverride> = {
	ctx: Context,
	input: unknown,
	next: Parameters<import('@trpc/server').TRPCMiddlewareFunction<Context, object, object, ContextOverride, unknown>>[0]['next'],
	path: string,
	signal: globalThis.AbortSignal | undefined
}

export type TrpcMiddlewareCallback<Context, ContextOverride> = ((arg0: TrpcMiddlewareOptions<Context, ContextOverride>) => ReturnType<import('@trpc/server').TRPCMiddlewareFunction<Context, object, object, ContextOverride, unknown>>)

//# sourceMappingURL=TrpcServer.ts.map
