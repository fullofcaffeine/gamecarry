import {httpLink, createTRPCUntypedClient} from "@trpc/client"
import {fetchRequestHandler} from "@trpc/server/adapters/fetch"
import {Register} from "../../../../genes/Register.js"

export function createProofClient(url) {
	const link = httpLink({"url": url});
	return createTRPCUntypedClient({"links": [link]});
}
export function queryProofClient(client, input, signal) {
	return client.query("archive.catalog", input, {"signal": signal});
}
export function mutateProofClient(client, input, signal) {
	return client.mutation("archive.delete", input, {"signal": signal});
}
export function handleProofFetch(router, request) {
	return fetchRequestHandler({"endpoint": "/trpc", "allowBatching": false, "req": request, "router": router, "createContext": function (_) {
		const context = {"requestId": "request-fetch", "principal": "account-proof"};
		return context;
	}, "onError": function (options) {
	}});
}
export function readProofClientErrorData(error) {
	return error.data;
}
//# sourceMappingURL=PublicSurface.js.map
