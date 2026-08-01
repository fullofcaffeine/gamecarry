import {initTRPC} from "@trpc/server"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcContext, ProofRouterRecord, ArchiveProcedureRecord, ResolverOptions, CatalogProbeOutput, DeleteProbeOutput} from "./TrpcTypes.js"

export function createProofRouter(): import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ProofRouterRecord> {
	const contextBuilder: ReturnType<typeof import('@trpc/server').initTRPC.context<RpcContext>> = initTRPC.context<{
		requestId: string
	}>();
	const t: ReturnType<ReturnType<typeof import('@trpc/server').initTRPC.context<RpcContext>>['create']> = contextBuilder.create();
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
	const archive: import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: RpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, ArchiveProcedureRecord> = t.router({"catalog": t.procedure.input(parseString).query(function (options: ResolverOptions<RpcContext, string>) {
		const output: CatalogProbeOutput = {"value": options.input, "requestId": options.ctx.requestId};
		return output;
	}), "delete": t.procedure.input($parseInt).mutation(function (options: ResolverOptions<RpcContext, number>) {
		const output: DeleteProbeOutput = {"accepted": options.input > 0, "requestId": options.ctx.requestId};
		return output;
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=RouterFactory.ts.map