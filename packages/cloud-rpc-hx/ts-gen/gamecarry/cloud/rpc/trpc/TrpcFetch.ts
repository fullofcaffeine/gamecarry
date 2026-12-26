import {Register} from "../../../../genes/Register.js"
import type {TRPCError} from "@trpc/server"

/**
 * Narrow public Fetch-adapter boundary; Hono remains outside this module.
 */
export type TrpcFetchContextOptions = {
	req: globalThis.Request,
	resHeaders: globalThis.Headers
}

export type TrpcFetchContextFactory<Context> = ((arg0: TrpcFetchContextOptions) => Context | globalThis.Promise<Context>)

export type TrpcFetchErrorOptions<Context> = {
	ctx: Context | undefined,
	error: TRPCError,
	input: unknown,
	path: string | undefined,
	req: globalThis.Request,
	type: 'query' | 'mutation' | 'subscription' | 'unknown'
}

export type TrpcFetchErrorHandler<Context> = ((arg0: TrpcFetchErrorOptions<Context>) => void)

export type TrpcFetchOptions<Router, Context> = {
	allowBatching: boolean,
	createContext: TrpcFetchContextFactory<Context>,
	endpoint: string,
	onError?: (TrpcFetchErrorHandler<Context>) | undefined,
	req: globalThis.Request,
	router: Router
}

//# sourceMappingURL=TrpcFetch.ts.map
