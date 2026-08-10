import {TRPCError, initTRPC} from "@trpc/server"
import {GameCarryProcedureCatalog} from "./GameCarryProcedureCatalog.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcSchema} from "../RpcSchema.js"
import type {TrpcParser, TrpcMiddlewareOptions, TrpcResolverOptions} from "../trpc/TrpcServer.js"
import type {GameCarryProcedureDef, GameCarryAsyncHandler, GameCarryHandlerOptions, GameCarryRpcFailureReporter, GameCarryRpcFailureReport, GameCarryRpcHandlers, GameCarryRpcRuntimeOptions, GameCarryRpcContext, GameCarryRouterRecord, GameCarryAuthenticatedRpcContext, GameCarryArchiveProcedureRecord} from "./GameCarryRpcTypes.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {AuthenticationState} from "../../../auth/AuthenticationState.js"
import type {Principal} from "../../../auth/Principal.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"

export class GameCarryRouterRuntime {
	static inputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value> {
		return GameCarryRouterRuntime.parser(schema, true);
	}
	static outputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value> {
		return GameCarryRouterRuntime.parser(schema, false);
	}
	static parser<Value>(schema: RpcSchema<Value>, input: boolean): TrpcParser<Value> {
		return function (raw: unknown) {
			const _g: Outcome<Value, RpcValidationFailure> = schema.decode(raw);
			switch (_g._hx_index) {
				case 0: {
					const value: Value = _g.data;
					return value;
					break;
				}
				case 1: {
					const _g1: RpcValidationFailure = _g.failure;
					if (input) {
						throw new TRPCError({"code": "BAD_REQUEST", "message": "The request does not match the procedure contract."});
					} else {
						throw GameCarryRouterRuntime.internalError();
					};
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		};
	}
	static invoke<Input, Output>(procedure: GameCarryProcedureDef<Input, Output>, handler: GameCarryAsyncHandler<Input, Output>, options: GameCarryHandlerOptions<Input>, reportFailure: GameCarryRpcFailureReporter): globalThis.Promise<Output> {
		try {
			return handler(options).then(function (outcome: Outcome<Output, RpcApplicationError>) {
				return GameCarryRouterRuntime.finish(procedure, options.ctx.requestId, outcome, reportFailure);
			}, function (_) {
				return GameCarryRouterRuntime.rejectUnexpected(procedure.id, options.ctx.requestId, options.signal, reportFailure);
			});
		}catch (_g_1) {
			return globalThis.Promise.reject((GameCarryRouterRuntime.isAborted(options.signal)) ? GameCarryRouterRuntime.cancelledError() : GameCarryRouterRuntime.reportUnexpected(procedure.id, options.ctx.requestId, reportFailure));
		};
	}
	static finish<Input, Output>(procedure: GameCarryProcedureDef<Input, Output>, requestId: string, outcome: Outcome<Output, RpcApplicationError>, reportFailure: GameCarryRpcFailureReporter): Output {
		switch (outcome._hx_index) {
			case 0: {
				const value: Output = outcome.data;
				return value;
				break;
			}
			case 1: {
				const error: RpcApplicationError = outcome.failure;
				throw GameCarryRouterRuntime.applicationError(procedure, requestId, error, reportFailure);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static applicationError<Input, Output>(procedure: GameCarryProcedureDef<Input, Output>, requestId: string, error: RpcApplicationError, reportFailure: GameCarryRpcFailureReporter): TRPCError {
		if (!GameCarryRouterRuntime.isDeclared(procedure, error.code)) {
			GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure.id, "requestId": requestId, "phase": "undeclaredApplicationError"});
			return GameCarryRouterRuntime.internalError();
		};
		const safe: RpcApplicationError = GameCarryRouterRuntime.normalizedError(error.code);
		return new TRPCError({"code": GameCarryRouterRuntime.trpcCode(error.code), "message": safe.message, "cause": safe});
	}
	static rejectUnexpected<Output>(procedure: "archive.catalog" | "archive.delete", requestId: string, signal: globalThis.AbortSignal | undefined, reportFailure: GameCarryRpcFailureReporter): Output {
		if (GameCarryRouterRuntime.isAborted(signal)) {
			throw GameCarryRouterRuntime.cancelledError();
		};
		throw GameCarryRouterRuntime.reportUnexpected(procedure, requestId, reportFailure);
	}
	static reportUnexpected(procedure: "archive.catalog" | "archive.delete", requestId: string, reportFailure: GameCarryRpcFailureReporter): TRPCError {
		GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure, "requestId": requestId, "phase": "handlerRejected"});
		return GameCarryRouterRuntime.internalError();
	}
	static isAborted(signal: globalThis.AbortSignal | undefined): boolean {
		const present: globalThis.AbortSignal | null = signal ?? null;
		if (present != null) {
			return present.aborted;
		} else {
			return false;
		};
	}
	static cancelledError(): TRPCError {
		return new TRPCError({"code": "CLIENT_CLOSED_REQUEST", "message": "The request was cancelled."});
	}
	static internalError(): TRPCError {
		return new TRPCError({"code": "INTERNAL_SERVER_ERROR", "message": "The request could not be completed."});
	}
	static isDeclared<Input, Output>(procedure: GameCarryProcedureDef<Input, Output>, code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): boolean {
		switch (procedure.businessErrorSet) {
			case "catalog": {
				return code == "CATALOG_UNAVAILABLE";
				break;
			}
			case "deleteArchive": {
				if (!(code == "ARCHIVE_ACCESS_DENIED" || code == "ARCHIVE_NOT_FOUND" || code == "ARCHIVE_DIGEST_CONFLICT" || code == "ARCHIVE_IDEMPOTENCY_CONFLICT")) {
					return code == "ARCHIVE_DELETE_FAILED";
				} else {
					return true;
				};
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static reportSafely(reporter: GameCarryRpcFailureReporter, report: GameCarryRpcFailureReport): void {
		try {
			reporter(report);
		}catch (_g_2) {
		};
	}
	static normalizedError(code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): RpcApplicationError {
		let facts: {
			message: string,
			retry: "backoff" | "immediate" | "never" | "userAction"
		};
		switch (code) {
			case "ARCHIVE_ACCESS_DENIED": {
				facts = {"message": "This account cannot access the archive.", "retry": "never"};
				break;
			}
			case "ARCHIVE_DELETE_FAILED": {
				facts = {"message": "The archive could not be deleted.", "retry": "backoff"};
				break;
			}
			case "ARCHIVE_DIGEST_CONFLICT": {
				facts = {"message": "The archive changed after it was selected.", "retry": "userAction"};
				break;
			}
			case "ARCHIVE_IDEMPOTENCY_CONFLICT": {
				facts = {"message": "The idempotency key refers to another operation.", "retry": "userAction"};
				break;
			}
			case "ARCHIVE_NOT_FOUND": {
				facts = {"message": "The archive was not found.", "retry": "never"};
				break;
			}
			case "CATALOG_UNAVAILABLE": {
				facts = {"message": "The archive catalog is temporarily unavailable.", "retry": "backoff"};
				break;
			}
			default: {
				facts = {"message": "The request could not be completed.", "retry": "never"};
			}
		};
		return {"formatVersion": "gamecarry.rpc-error@1", "code": code, "message": facts.message, "retry": facts.retry, "details": [], "issues": []};
	}
	static trpcCode(code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): 'BAD_REQUEST' | 'UNAUTHORIZED' | 'FORBIDDEN' | 'NOT_FOUND' | 'CONFLICT' | 'PRECONDITION_FAILED' | 'SERVICE_UNAVAILABLE' | 'CLIENT_CLOSED_REQUEST' | 'INTERNAL_SERVER_ERROR' {
		switch (code) {
			case "ARCHIVE_ACCESS_DENIED": {
				return "FORBIDDEN";
				break;
			}
			case "ARCHIVE_DELETE_FAILED":case "CATALOG_UNAVAILABLE": {
				return "SERVICE_UNAVAILABLE";
				break;
			}
			case "ARCHIVE_DIGEST_CONFLICT": {
				return "PRECONDITION_FAILED";
				break;
			}
			case "ARCHIVE_IDEMPOTENCY_CONFLICT": {
				return "CONFLICT";
				break;
			}
			case "ARCHIVE_NOT_FOUND": {
				return "NOT_FOUND";
				break;
			}
			default: {
				return "INTERNAL_SERVER_ERROR";
			}
		};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.server.GameCarryRouterRuntime"
	}
	get __class__(): Function {
		return GameCarryRouterRuntime
	}
}
Register.setHxClass("gamecarry.cloud.rpc.server.GameCarryRouterRuntime", GameCarryRouterRuntime);

export function createGameCarryRouter(handlers: GameCarryRpcHandlers, options: GameCarryRpcRuntimeOptions): import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, GameCarryRouterRecord> {
	const contextBuilder: ReturnType<typeof import('@trpc/server').initTRPC.context<GameCarryRpcContext>> = initTRPC.context<{
		authentication: AuthenticationState<string>,
		requestId: string
	}>();
	const t: ReturnType<ReturnType<typeof import('@trpc/server').initTRPC.context<GameCarryRpcContext>>['create']> = contextBuilder.create();
	const authenticated: import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthenticatedRpcContext, unknown> = t.middleware<{
		principalId: string,
		requestId: string
	}>(function (options: TrpcMiddlewareOptions<GameCarryRpcContext, GameCarryAuthenticatedRpcContext>) {
		let context: GameCarryAuthenticatedRpcContext;
		const _g_3: AuthenticationState<string> = options.ctx.authentication;
		switch (_g_3._hx_index) {
			case 0: {
				throw new TRPCError({"code": "UNAUTHORIZED", "message": "Authentication is required."});
				break;
			}
			case 1: {
				const principal: Principal<string> = _g_3.principal;
				context = {"requestId": options.ctx.requestId, "principalId": principal.id};
				break;
			}
		};
		return options.next({"ctx": context});
	});
	const catalog: GameCarryProcedureDef<CatalogInput, CatalogPage> = GameCarryProcedureCatalog.catalog();
	const deleteArchive: GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt> = GameCarryProcedureCatalog.deleteArchive();
	const reportFailure: GameCarryRpcFailureReporter = options.reportFailure;
	const archive: import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: import('@trpc/server').TRPCDefaultErrorShape; readonly transformer: false }, GameCarryArchiveProcedureRecord> = t.router({"catalog": t.procedure.use(authenticated).input(GameCarryRouterRuntime.inputParser(catalog.input)).output(GameCarryRouterRuntime.outputParser(catalog.output)).query(function (options: TrpcResolverOptions<GameCarryAuthenticatedRpcContext, CatalogInput>) {
		return GameCarryRouterRuntime.invoke(catalog, handlers.catalog, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, reportFailure);
	}), "delete": t.procedure.use(authenticated).input(GameCarryRouterRuntime.inputParser(deleteArchive.input)).output(GameCarryRouterRuntime.outputParser(deleteArchive.output)).mutation(function (options: TrpcResolverOptions<GameCarryAuthenticatedRpcContext, DeleteArchiveInput>) {
		return GameCarryRouterRuntime.invoke(deleteArchive, handlers.deleteArchive, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, reportFailure);
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=GameCarryRouterFactory.ts.map