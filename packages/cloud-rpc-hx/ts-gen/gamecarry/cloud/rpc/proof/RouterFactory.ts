import {initTRPC, TRPCError} from "@trpc/server"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcContext, ProofRouterRecord, ProtectedRpcContext, ArchiveProcedureRecord} from "./TrpcTypes.js"
import type {TrpcMiddlewareOptions, TrpcResolverOptions} from "../trpc/TrpcServer.js"

export function createProofRouter(): import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord> {
	const contextBuilder: ReturnType<typeof import('@trpc/server').initTRPC.context<RpcContext>> = initTRPC.context<{
		principal: string | null,
		requestId: string
	}>();
	const t: import('@trpc/server').TRPCRootObject<RpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<RpcContext, import('@trpc/server').TRPCDefaultErrorShape> }, { ctx: RpcContext; meta: object; errorShape: import('@trpc/server').TRPCDefaultErrorShape; transformer: false }> = contextBuilder.create();
	const parseString: ((raw: unknown) => string) = function (raw: unknown) {
		const value: string | null = UnknownNarrow.string(raw);
		if (value == null) {
			throw new globalThis.Error("Expected a string");
		};
		return value;
	};
	const $parseInt: ((raw: unknown) => number) = function (raw: unknown) {
		const value: number | null = UnknownNarrow.int32(raw);
		if (value == null) {
			throw new globalThis.Error("Expected a signed 32-bit integer");
		};
		return value;
	};
	const parseBool: ((raw: unknown) => boolean) = function (raw: unknown) {
		const value: boolean | null = UnknownNarrow.bool(raw);
		if (value == null) {
			throw new globalThis.Error("Expected a boolean");
		};
		return value;
	};
	const authenticated: import('@trpc/server').TRPCMiddlewareBuilder<RpcContext, object, ProtectedRpcContext, unknown> = t.middleware<{
		principal: string,
		requestId: string
	}>(function (options: TrpcMiddlewareOptions<RpcContext, ProtectedRpcContext>) {
		const principal: string | null = options.ctx.principal;
		if (principal == null) {
			throw new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("UNAUTHORIZED"), "message": "Authentication required"});
		};
		const context: ProtectedRpcContext = {"requestId": options.ctx.requestId, "principal": principal};
		return options.next({"ctx": context});
	});
	const archive: import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ArchiveProcedureRecord> = t.router({"catalog": t.procedure.use(authenticated).input(parseString).output(parseString).query(function (options: TrpcResolverOptions<ProtectedRpcContext, string>) {
		return "" + options.input + ":" + options.ctx.requestId + ":" + options.ctx.principal;
	}), "delete": t.procedure.use(authenticated).input($parseInt).output(parseBool).mutation(function (options: TrpcResolverOptions<ProtectedRpcContext, number>) {
		return options.input > 0;
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=RouterFactory.ts.map
