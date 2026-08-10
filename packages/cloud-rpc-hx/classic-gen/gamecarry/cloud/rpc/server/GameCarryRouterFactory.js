import {AuthorizationDenial} from "../../../auth/AuthorizationDenial.js"
import {TRPCError, initTRPC} from "@trpc/server"
import {GameCarryProcedureCatalog} from "./GameCarryProcedureCatalog.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Builds the three access forms without changing product resource policy.
 */
export const GameCarryAccessMiddleware = Register.hxClasses()["gamecarry.cloud.rpc.server.GameCarryAccessMiddleware"] =
class GameCarryAccessMiddleware {
	static publicProcedure(t, access) {
		const _g = access;
		switch (_g._hx_index) {
			case 0:
				break
			case 1:
				throw GameCarryRouterRuntime.internalError();
				break
			case 2:
				const _g1 = _g.permission;
				throw GameCarryRouterRuntime.internalError();
				break
		};
		return t.middleware(function (options) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			return options.next({"ctx": {"requestId": options.ctx.requestId}});
		});
	}
	static authenticatedProcedure(t, access) {
		const _g = access;
		switch (_g._hx_index) {
			case 0:
				throw GameCarryRouterRuntime.internalError();
				break
			case 1:
				break
			case 2:
				const _g1 = _g.permission;
				throw GameCarryRouterRuntime.internalError();
				break
		};
		return t.middleware(function (options) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const principal = GameCarryAccessMiddleware.requirePrincipal(options.ctx.authentication);
			return options.next({"ctx": {"requestId": options.ctx.requestId, "principal": principal}});
		});
	}
	static requires(t, procedure, access, policy, reportFailure) {
		let permission;
		const _g = access;
		switch (_g._hx_index) {
			case 0:case 1:
				throw GameCarryRouterRuntime.internalError();
				break
			case 2:
				const value = _g.permission;
				permission = value;
				break
		};
		return t.middleware(function (options) {
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const principal = GameCarryAccessMiddleware.requirePrincipal(options.ctx.authentication);
			let decision;
			try {
				decision = policy.decide(principal, permission);
			}catch (_g) {
				GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure, "requestId": options.ctx.requestId, "phase": "authorizationPolicyFailed"});
				throw GameCarryRouterRuntime.internalError();
			};
			switch (decision._hx_index) {
				case 0:
					break
				case 1:
					const reason = decision.reason;
					throw GameCarryAccessMiddleware.authorizationError(reason);
					break
			};
			if (GameCarryRouterRuntime.isAborted(options.signal)) {
				throw GameCarryRouterRuntime.cancelledError();
			};
			const context = {"requestId": options.ctx.requestId, "principal": principal, "permission": permission};
			return options.next({"ctx": context});
		});
	}
	static requirePrincipal(authentication) {
		switch (authentication._hx_index) {
			case 0:
				throw GameCarryAccessMiddleware.authorizationError(AuthorizationDenial.AuthenticationRequired);
				break
			case 1:
				const value = authentication.principal;
				return value;
				break
		};
	}
	static authorizationError(reason) {
		switch (reason._hx_index) {
			case 0:
				return new TRPCError({"code": "UNAUTHORIZED", "message": "Authentication is required."});
				break
			case 1:
				return new TRPCError({"code": "FORBIDDEN", "message": "Permission is required."});
				break
			case 2:
				return new TRPCError({"code": "FORBIDDEN", "message": "Fresh authentication is required."});
				break
		};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.server.GameCarryAccessMiddleware"
	}
	get __class__() {
		return GameCarryAccessMiddleware
	}
}

export const GameCarryRouterRuntime = Register.hxClasses()["gamecarry.cloud.rpc.server.GameCarryRouterRuntime"] =
class GameCarryRouterRuntime {
	static inputParser(schema) {
		return GameCarryRouterRuntime.parser(schema, true);
	}
	static outputParser(schema) {
		return GameCarryRouterRuntime.parser(schema, false);
	}
	static parser(schema, input) {
		return function (raw) {
			const _g = schema.decode(raw);
			switch (_g._hx_index) {
				case 0:
					const value = _g.data;
					return value;
					break
				case 1:
					const _g1 = _g.failure;
					if (input) {
						throw new TRPCError({"code": "BAD_REQUEST", "message": "The request does not match the procedure contract."});
					} else {
						throw GameCarryRouterRuntime.internalError();
					};
					break
			};
		};
	}
	static invoke(procedure, handler, options, requestId, reportFailure) {
		try {
			return handler(options).then(function (outcome) {
				return GameCarryRouterRuntime.finish(procedure, requestId, outcome, reportFailure);
			}, function (_) {
				return GameCarryRouterRuntime.rejectUnexpected(procedure.id, requestId, options.signal, reportFailure);
			});
		}catch (_g) {
			return Promise.reject((GameCarryRouterRuntime.isAborted(options.signal)) ? GameCarryRouterRuntime.cancelledError() : GameCarryRouterRuntime.reportUnexpected(procedure.id, requestId, reportFailure));
		};
	}
	static finish(procedure, requestId, outcome, reportFailure) {
		switch (outcome._hx_index) {
			case 0:
				const value = outcome.data;
				return value;
				break
			case 1:
				const error = outcome.failure;
				throw GameCarryRouterRuntime.applicationError(procedure, requestId, error, reportFailure);
				break
		};
	}
	static applicationError(procedure, requestId, error, reportFailure) {
		if (!GameCarryRouterRuntime.isDeclared(procedure, error.code)) {
			GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure.id, "requestId": requestId, "phase": "undeclaredApplicationError"});
			return GameCarryRouterRuntime.internalError();
		};
		const safe = GameCarryRouterRuntime.normalizedError(error.code);
		return new TRPCError({"code": GameCarryRouterRuntime.trpcCode(error.code), "message": safe.message, "cause": safe});
	}
	static rejectUnexpected(procedure, requestId, signal, reportFailure) {
		if (GameCarryRouterRuntime.isAborted(signal)) {
			throw GameCarryRouterRuntime.cancelledError();
		};
		throw GameCarryRouterRuntime.reportUnexpected(procedure, requestId, reportFailure);
	}
	static reportUnexpected(procedure, requestId, reportFailure) {
		GameCarryRouterRuntime.reportSafely(reportFailure, {"procedure": procedure, "requestId": requestId, "phase": "handlerRejected"});
		return GameCarryRouterRuntime.internalError();
	}
	static isAborted(signal) {
		const present = signal ?? null;
		if (present != null) {
			return present.aborted;
		} else {
			return false;
		};
	}
	static cancelledError() {
		return new TRPCError({"code": "CLIENT_CLOSED_REQUEST", "message": "The request was cancelled."});
	}
	static internalError() {
		return new TRPCError({"code": "INTERNAL_SERVER_ERROR", "message": "The request could not be completed."});
	}
	static isDeclared(procedure, code) {
		switch (procedure.businessErrorSet) {
			case "catalog":
				return code == "CATALOG_UNAVAILABLE";
				break
			case "deleteArchive":
				if (!(code == "ARCHIVE_ACCESS_DENIED" || code == "ARCHIVE_NOT_FOUND" || code == "ARCHIVE_DIGEST_CONFLICT" || code == "ARCHIVE_IDEMPOTENCY_CONFLICT")) {
					return code == "ARCHIVE_DELETE_FAILED";
				} else {
					return true;
				};
				break
		};
	}
	static reportSafely(reporter, report) {
		try {
			reporter(report);
		}catch (_g) {
		};
	}
	static normalizedError(code) {
		let facts;
		switch (code) {
			case "ARCHIVE_ACCESS_DENIED":
				facts = {"message": "This account cannot access the archive.", "retry": "never"};
				break
			case "ARCHIVE_DELETE_FAILED":
				facts = {"message": "The archive could not be deleted.", "retry": "backoff"};
				break
			case "ARCHIVE_DIGEST_CONFLICT":
				facts = {"message": "The archive changed after it was selected.", "retry": "userAction"};
				break
			case "ARCHIVE_IDEMPOTENCY_CONFLICT":
				facts = {"message": "The idempotency key refers to another operation.", "retry": "userAction"};
				break
			case "ARCHIVE_NOT_FOUND":
				facts = {"message": "The archive was not found.", "retry": "never"};
				break
			case "CATALOG_UNAVAILABLE":
				facts = {"message": "The archive catalog is temporarily unavailable.", "retry": "backoff"};
				break
			default:
			facts = {"message": "The request could not be completed.", "retry": "never"};
		};
		return {"formatVersion": "gamecarry.rpc-error@1", "code": code, "message": facts.message, "retry": facts.retry, "details": [], "issues": []};
	}
	static trpcCode(code) {
		switch (code) {
			case "ARCHIVE_ACCESS_DENIED":
				return "FORBIDDEN";
				break
			case "ARCHIVE_DELETE_FAILED":case "CATALOG_UNAVAILABLE":
				return "SERVICE_UNAVAILABLE";
				break
			case "ARCHIVE_DIGEST_CONFLICT":
				return "PRECONDITION_FAILED";
				break
			case "ARCHIVE_IDEMPOTENCY_CONFLICT":
				return "CONFLICT";
				break
			case "ARCHIVE_NOT_FOUND":
				return "NOT_FOUND";
				break
			default:
			return "INTERNAL_SERVER_ERROR";
		};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.server.GameCarryRouterRuntime"
	}
	get __class__() {
		return GameCarryRouterRuntime
	}
}

/**
 * Creates the real two-procedure GameCarry router from typed application
 * handlers. Haxe owns contracts and policy; tRPC owns transport execution.
 */
export function createGameCarryRouter(handlers, options) {
	const contextBuilder = initTRPC.context();
	const t = contextBuilder.create();
	const catalog = GameCarryProcedureCatalog.catalog();
	const deleteArchive = GameCarryProcedureCatalog.deleteArchive();
	const reportFailure = options.reportFailure;
	const catalogAccess = GameCarryAccessMiddleware.requires(t, catalog.id, catalog.access, options.permissionPolicy, reportFailure);
	const deleteAccess = GameCarryAccessMiddleware.requires(t, deleteArchive.id, deleteArchive.access, options.permissionPolicy, reportFailure);
	const archive = t.router({"catalog": t.procedure.use(catalogAccess).input(GameCarryRouterRuntime.inputParser(catalog.input)).output(GameCarryRouterRuntime.outputParser(catalog.output)).query(function (options) {
		return GameCarryRouterRuntime.invoke(catalog, handlers.catalog, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, options.ctx.requestId, reportFailure);
	}), "delete": t.procedure.use(deleteAccess).input(GameCarryRouterRuntime.inputParser(deleteArchive.input)).output(GameCarryRouterRuntime.outputParser(deleteArchive.output)).mutation(function (options) {
		return GameCarryRouterRuntime.invoke(deleteArchive, handlers.deleteArchive, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, options.ctx.requestId, reportFailure);
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=GameCarryRouterFactory.js.map