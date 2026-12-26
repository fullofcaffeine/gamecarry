import {httpLink, createTRPCUntypedClient} from "@trpc/client"
import {fetchRequestHandler} from "@trpc/server/adapters/fetch"
import {Register} from "../../../../genes/Register.js"
import type {RpcContext, ProofRouterRecord} from "./TrpcTypes.js"
import type {TrpcFetchContextOptions, TrpcFetchErrorOptions} from "../trpc/TrpcFetch.js"

export function createProofClient(url: string): ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>> {
	const link: ReturnType<typeof import('@trpc/client').httpLink<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>> = httpLink<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>({"url": url});
	return createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>({"links": [link]});
}
export function queryProofClient(client: ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>>, input: unknown, signal: globalThis.AbortSignal): globalThis.Promise<unknown> {
	return client.query("archive.catalog", input, {"signal": signal});
}
export function mutateProofClient(client: ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>>, input: unknown, signal: globalThis.AbortSignal): globalThis.Promise<unknown> {
	return client.mutation("archive.delete", input, {"signal": signal});
}
export function handleProofFetch(router: import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>, request: globalThis.Request): globalThis.Promise<globalThis.Response> {
	return fetchRequestHandler({"endpoint": "/trpc", "allowBatching": false, "req": request, "router": router, "createContext": function (_: TrpcFetchContextOptions) {
		const context: RpcContext = {"requestId": "request-fetch", "principal": "account-proof"};
		return context;
	}, "onError": function (options: TrpcFetchErrorOptions<RpcContext>) {
	}});
}
export function readProofClientErrorData(error: import('@trpc/client').TRPCClientError<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord>>): unknown | undefined {
	return error.data;
}
//# sourceMappingURL=PublicSurface.ts.map
