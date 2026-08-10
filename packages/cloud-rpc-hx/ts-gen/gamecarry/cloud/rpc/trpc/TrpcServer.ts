import {Register} from "../../../../genes/Register.js"

export type TrpcErrorOptions = {
	cause?: unknown,
	code: 'BAD_REQUEST' | 'UNAUTHORIZED' | 'FORBIDDEN' | 'NOT_FOUND' | 'CONFLICT' | 'PRECONDITION_FAILED' | 'SERVICE_UNAVAILABLE' | 'CLIENT_CLOSED_REQUEST' | 'INTERNAL_SERVER_ERROR',
	message?: string | undefined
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