import {AuthorizationDenial} from "../../../auth/AuthorizationDenial.js"
import {TRPCError, initTRPC} from "@trpc/server"
import {SafeRpcRecord} from "../schema/SafeRpcRecord.js"
import {RpcApplicationErrorRpcSchema} from "../schema/RpcApplicationErrorRpcSchema.js"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {GameCarryProcedureCatalog} from "./GameCarryProcedureCatalog.js"
import {Register} from "../../../../genes/Register.js"
import type {GameCarryRpcContext, GameCarryRpcAccessRule, GameCarryPublicRpcContext, GameCarryAuthenticatedRpcContext, GameCarryRpcFailureReporter, GameCarryAuthorizedRpcContext, GameCarryRpcErrorShape, GameCarryProcedureDef, GameCarryAsyncHandler, GameCarryHandlerOptions, GameCarryRpcFailureReport, GameCarryRpcErrorExtension, GameCarryRpcHandlers, GameCarryRpcRuntimeOptions, GameCarryRouterRecord, GameCarryArchiveProcedureRecord} from "./GameCarryRpcTypes.js"
import type {PermissionPolicy} from "../../../auth/PermissionPolicy.js"
import type {GameCarryPermission} from "../../../auth/gamecarry/GameCarryPermission.js"
import type {AuthenticationState} from "../../../auth/AuthenticationState.js"
import type {Principal} from "../../../auth/Principal.js"
import type {TrpcMiddlewareOptions, TrpcErrorFormatterOptions, TrpcParser, TrpcResolverOptions} from "../trpc/TrpcServer.js"
import type {AuthorizationDecision} from "../../../auth/AuthorizationDecision.js"
import type {RpcSchema} from "../RpcSchema.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {RpcPropertyRead} from "../schema/SafeRpcRecord.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"

/**
 * Builds the three access forms without changing product resource policy.
 */
export class GameCarryAccessMiddleware {
	static publicProcedure<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, access: GameCarryRpcAccessRule): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryPublicRpcContext, unknown> {
		const _g: GameCarryRpcAccessRule = access;
		switch (_g._hx_index) {
			case 0: {
				break;
			}
			case 1: {
				throw GameCarryRouterRuntime.internalError();
				break;
			}
			case 2: {
				const _g1: GameCarryPermission = _g.permission;
				throw GameCarryRouterRuntime.internalError();
				break;
			}
		};
		return t.middleware<{
			requestId: string
		}>(function (options: TrpcMiddlewareOptions<GameCarryRpcContext, {
			requestId: string
		}>) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			return options.next({"ctx": {"requestId": options.ctx.requestId}});
		});
	}
	static authenticatedProcedure<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, access: GameCarryRpcAccessRule): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthenticatedRpcContext, unknown> {
		const _g_1: GameCarryRpcAccessRule = access;
		switch (_g_1._hx_index) {
			case 0: {
				throw GameCarryRouterRuntime.internalError();
				break;
			}
			case 1: {
				break;
			}
			case 2: {
				const _g1_1: GameCarryPermission = _g_1.permission;
				throw GameCarryRouterRuntime.internalError();
				break;
			}
		};
		return t.middleware<{
			principal: Principal<string>,
			requestId: string
		}>(function (options: TrpcMiddlewareOptions<GameCarryRpcContext, {
			principal: Principal<string>,
			requestId: string
		}>) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const principal: Principal<string> = GameCarryAccessMiddleware.requirePrincipal(options.ctx.authentication);
			return options.next({"ctx": {"requestId": options.ctx.requestId, "principal": principal}});
		});
	}
	static requires<ErrorShape>(t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, ErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: ErrorShape; transformer: false }>, procedure: "archive.catalog" | "archive.delete", access: GameCarryRpcAccessRule, policy: PermissionPolicy<string, GameCarryPermission>, reportFailure: GameCarryRpcFailureReporter): import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthorizedRpcContext, unknown> {
		let permission: GameCarryPermission;
		const _g_2: GameCarryRpcAccessRule = access;
		switch (_g_2._hx_index) {
			case 0:case 1: {
				throw GameCarryRouterRuntime.internalError();
				break;
			}
			case 2: {
				const value: GameCarryPermission = _g_2.permission;
				permission = value;
				break;
			}
		};
		return t.middleware<{
			permission: GameCarryPermission,
			principal: Principal<string>,
			requestId: string
		}>(function (options: TrpcMiddlewareOptions<GameCarryRpcContext, GameCarryAuthorizedRpcContext>) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const principal: Principal<string> = GameCarryAccessMiddleware.requirePrincipal(options.ctx.authentication);
			let decision: AuthorizationDecision;
			try {
				decision = policy.decide(principal, permission);
			}catch (_g_3) {
				GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure, "requestId": options.ctx.requestId, "phase": "authorizationPolicyFailed"});
				throw GameCarryRouterRuntime.internalError();
			};
			switch (decision._hx_index) {
				case 0: {
					break;
				}
				case 1: {
					const reason: AuthorizationDenial = decision.reason;
					throw GameCarryAccessMiddleware.authorizationError(reason);
					break;
				}
			};
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const context: GameCarryAuthorizedRpcContext = {"requestId": options.ctx.requestId, "principal": principal, "permission": permission};
			return options.next({"ctx": context});
		});
	}
	static requirePrincipal(authentication: AuthenticationState<string>): Principal<string> {
		switch (authentication._hx_index) {
			case 0: {
				throw GameCarryAccessMiddleware.authorizationError(AuthorizationDenial.AuthenticationRequired);
				break;
			}
			case 1: {
				const value: Principal<string> = authentication.principal;
				return value;
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static authorizationError(reason: AuthorizationDenial): TRPCError {
		switch (reason._hx_index) {
			case 0: {
				return new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("UNAUTHORIZED"), "message": "Authentication is required."});
				break;
			}
			case 1: {
				return new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("FORBIDDEN"), "message": "Permission is required."});
				break;
			}
			case 2: {
				return new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("FORBIDDEN"), "message": "Fresh authentication is required."});
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.server.GameCarryAccessMiddleware"
	}
	get __class__(): Function {
		return GameCarryAccessMiddleware
	}
}
Register.setHxClass("gamecarry.cloud.rpc.server.GameCarryAccessMiddleware", GameCarryAccessMiddleware);

export class GameCarryRouterRuntime {
	static formatError(options: TrpcErrorFormatterOptions<GameCarryRpcContext>): GameCarryRpcErrorShape {
		const context: GameCarryRpcContext | null = options.ctx ?? null;
		const applicationCause: {
			application: RpcApplicationError,
			procedure: "archive.catalog" | "archive.delete",
			requestId: string
		} | null = GameCarryRouterRuntime.readApplicationCause(options.error.cause);
		const procedure: "archive.catalog" | "archive.delete" | null = GameCarryRouterRuntime.procedureForPath(options.path ?? null);
		const extension: GameCarryRpcErrorExtension = (applicationCause != null && applicationCause.procedure == procedure) ? GameCarryRouterRuntime.applicationExtension(applicationCause) : GameCarryRouterRuntime.protocolExtension(procedure, (context == null) ? null : context.requestId);
		return {"message": options.shape.message, "code": options.shape.code, "data": {"code": options.shape.data.code, "httpStatus": options.shape.data.httpStatus, "path": options.shape.data.path, "gamecarry": extension}};
	}
	static inputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value> {
		return GameCarryRouterRuntime.parser(schema, true);
	}
	static outputParser<Value>(schema: RpcSchema<Value>): TrpcParser<Value> {
		return GameCarryRouterRuntime.parser(schema, false);
	}
	static parser<Value>(schema: RpcSchema<Value>, input: boolean): TrpcParser<Value> {
		return function (raw: unknown) {
			const _g_4: Outcome<Value, RpcValidationFailure> = schema.decode(raw);
			switch (_g_4._hx_index) {
				case 0: {
					const value: Value = _g_4.data;
					return value;
					break;
				}
				case 1: {
					const _g1_2: RpcValidationFailure = _g_4.failure;
					if (input) {
						throw new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("BAD_REQUEST"), "message": "The request does not match the procedure contract."});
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
	static invoke<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, handler: GameCarryAsyncHandler<Input, Output, HandlerContext>, options: GameCarryHandlerOptions<Input, HandlerContext>, requestId: string, reportFailure: GameCarryRpcFailureReporter): globalThis.Promise<Output> {
		try {
			return handler(options).then(function (outcome: Outcome<Output, RpcApplicationError>) {
				return GameCarryRouterRuntime.finish(procedure, requestId, outcome, reportFailure);
			}, function (_) {
				return GameCarryRouterRuntime.rejectUnexpected(procedure.id, requestId, options.signal, reportFailure);
			});
		}catch (_g_5) {
			return globalThis.Promise.reject((GameCarryRouterRuntime.isAborted(options.signal)) ? GameCarryRouterRuntime.cancelledError() : GameCarryRouterRuntime.reportUnexpected(procedure.id, requestId, reportFailure));
		};
	}
	static finish<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, requestId: string, outcome: Outcome<Output, RpcApplicationError>, reportFailure: GameCarryRpcFailureReporter): Output {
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
	static applicationError<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, requestId: string, error: RpcApplicationError, reportFailure: GameCarryRpcFailureReporter): TRPCError {
		if (!GameCarryRouterRuntime.isDeclared(procedure, error.code)) {
			GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure.id, "requestId": requestId, "phase": "undeclaredApplicationError"});
			return GameCarryRouterRuntime.internalError();
		};
		const safe: RpcApplicationError = GameCarryRouterRuntime.normalizedError(error.code);
		return new TRPCError({"code": GameCarryRouterRuntime.trpcCode(error.code), "message": safe.message, "cause": {"formatVersion": Register.unsafeCast<'gamecarry.rpc-call-error@1'>("gamecarry.rpc-call-error@1"), "procedure": procedure.id, "requestId": requestId, "application": safe}});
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
		return new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("CLIENT_CLOSED_REQUEST"), "message": "The request was cancelled."});
	}
	static internalError(): TRPCError {
		return new TRPCError({"code": Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("INTERNAL_SERVER_ERROR"), "message": "The request could not be completed."});
	}
	static isDeclared<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): boolean {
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
		}catch (_g_6) {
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
		return {"formatVersion": Register.unsafeCast<'gamecarry.rpc-error@1'>("gamecarry.rpc-error@1"), "code": code, "message": facts.message, "retry": facts.retry, "details": [], "issues": []};
	}
	static procedureForPath(path: string | null): "archive.catalog" | "archive.delete" | null {
		if (path == null) {
			return null;
		} else {
			switch (path) {
				case "archive.catalog": {
					return "archive.catalog";
					break;
				}
				case "archive.delete": {
					return "archive.delete";
					break;
				}
				default: {
					return null;
				}
			};
		};
	}
	static applicationExtension(cause: {
		application: RpcApplicationError,
		procedure: "archive.catalog" | "archive.delete",
		requestId: string
	}): GameCarryRpcErrorExtension {
		return {"formatVersion": Register.unsafeCast<'gamecarry.rpc-call-error@1'>("gamecarry.rpc-call-error@1"), "requestId": cause.requestId, "procedure": cause.procedure, "application": cause.application};
	}
	static protocolExtension(procedure: "archive.catalog" | "archive.delete" | null, requestId: string | null): GameCarryRpcErrorExtension {
		return {"formatVersion": Register.unsafeCast<'gamecarry.rpc-call-error@1'>("gamecarry.rpc-call-error@1"), "requestId": requestId, "procedure": procedure, "application": null};
	}
	static readApplicationCause(raw: globalThis.Error | undefined): {
		application: RpcApplicationError,
		procedure: "archive.catalog" | "archive.delete",
		requestId: string
	} | null {
		const value: globalThis.Error | null = raw ?? null;
		if (value == null) {
			return null;
		};
		const container: unknown = value;
		const formatVersion: string | null = GameCarryRouterRuntime.ownString(container, "formatVersion");
		const procedureText: string | null = GameCarryRouterRuntime.ownString(container, "procedure");
		const requestId: string | null = GameCarryRouterRuntime.ownString(container, "requestId");
		let applicationRaw: unknown;
		const _g_7: RpcPropertyRead = SafeRpcRecord.readOwn(container, "application");
		switch (_g_7._hx_index) {
			case 0:case 1: {
				return null;
				break;
			}
			case 2: {
				const application: unknown = _g_7.value;
				applicationRaw = application;
				break;
			}
			default: {
				throw "unreachable";
			}
		};
		if (formatVersion != Register.unsafeCast<'gamecarry.rpc-call-error@1'>("gamecarry.rpc-call-error@1") || requestId == null) {
			return null;
		};
		const procedure: "archive.catalog" | "archive.delete" | null = GameCarryRouterRuntime.procedureForPath(procedureText);
		if (procedure == null) {
			return null;
		};
		const _g1_3: Outcome<RpcApplicationError, RpcValidationFailure> = RpcApplicationErrorRpcSchema.instance.decode(applicationRaw);
		switch (_g1_3._hx_index) {
			case 0: {
				const application1: RpcApplicationError = _g1_3.data;
				return {"procedure": procedure, "requestId": requestId, "application": application1};
				break;
			}
			case 1: {
				const _g2: RpcValidationFailure = _g1_3.failure;
				return null;
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static ownString(container: unknown, name: string): string | null {
		const _g_8: RpcPropertyRead = SafeRpcRecord.readOwn(container, name);
		switch (_g_8._hx_index) {
			case 0:case 1: {
				return null;
				break;
			}
			case 2: {
				const value: unknown = _g_8.value;
				return UnknownNarrow.string(value);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static trpcCode(code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): import('@trpc/server').TRPC_ERROR_CODE_KEY {
		switch (code) {
			case "ARCHIVE_ACCESS_DENIED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("FORBIDDEN");
				break;
			}
			case "ARCHIVE_DELETE_FAILED":case "CATALOG_UNAVAILABLE": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("SERVICE_UNAVAILABLE");
				break;
			}
			case "ARCHIVE_DIGEST_CONFLICT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("PRECONDITION_FAILED");
				break;
			}
			case "ARCHIVE_IDEMPOTENCY_CONFLICT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("CONFLICT");
				break;
			}
			case "ARCHIVE_NOT_FOUND": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("NOT_FOUND");
				break;
			}
			default: {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("INTERNAL_SERVER_ERROR");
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

export function createGameCarryRouter(handlers: GameCarryRpcHandlers, options: GameCarryRpcRuntimeOptions): import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord> {
	const contextBuilder: ReturnType<typeof import('@trpc/server').initTRPC.context<GameCarryRpcContext>> = initTRPC.context<{
		authentication: AuthenticationState<string>,
		requestId: string
	}>();
	const t: import('@trpc/server').TRPCRootObject<GameCarryRpcContext, object, { errorFormatter: import('@trpc/server').TRPCErrorFormatter<GameCarryRpcContext, GameCarryRpcErrorShape> }, { ctx: GameCarryRpcContext; meta: object; errorShape: GameCarryRpcErrorShape; transformer: false }> = contextBuilder.create({"errorFormatter": function (formatterOptions: TrpcErrorFormatterOptions<GameCarryRpcContext>) {
		return GameCarryRouterRuntime.formatError(formatterOptions);
	}});
	const catalog: GameCarryProcedureDef<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext> = GameCarryProcedureCatalog.catalog();
	const deleteArchive: GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext> = GameCarryProcedureCatalog.deleteArchive();
	const reportFailure: GameCarryRpcFailureReporter = options.reportFailure;
	const catalogAccess: import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthorizedRpcContext, unknown> = GameCarryAccessMiddleware.requires(t, catalog.id, catalog.access, options.permissionPolicy, reportFailure);
	const deleteAccess: import('@trpc/server').TRPCMiddlewareBuilder<GameCarryRpcContext, object, GameCarryAuthorizedRpcContext, unknown> = GameCarryAccessMiddleware.requires(t, deleteArchive.id, deleteArchive.access, options.permissionPolicy, reportFailure);
	const archive: import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryArchiveProcedureRecord> = t.router({"catalog": t.procedure.use(catalogAccess).input(GameCarryRouterRuntime.inputParser(catalog.input)).output(GameCarryRouterRuntime.outputParser(catalog.output)).query(function (options: TrpcResolverOptions<GameCarryAuthorizedRpcContext, CatalogInput>) {
		return GameCarryRouterRuntime.invoke(catalog, handlers.catalog, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, options.ctx.requestId, reportFailure);
	}), "delete": t.procedure.use(deleteAccess).input(GameCarryRouterRuntime.inputParser(deleteArchive.input)).output(GameCarryRouterRuntime.outputParser(deleteArchive.output)).mutation(function (options: TrpcResolverOptions<GameCarryAuthorizedRpcContext, DeleteArchiveInput>) {
		return GameCarryRouterRuntime.invoke(deleteArchive, handlers.deleteArchive, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, options.ctx.requestId, reportFailure);
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=GameCarryRouterFactory.ts.map
