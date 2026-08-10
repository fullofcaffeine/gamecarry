import {TRPCError, initTRPC} from "@trpc/server"
import {GameCarryProcedureCatalog} from "./GameCarryProcedureCatalog.js"
import {Register} from "../../../../genes/Register.js"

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
	static invoke(procedure, handler, options, reportFailure) {
		try {
			return handler(options).then(function (outcome) {
				return GameCarryRouterRuntime.finish(procedure, options.ctx.requestId, outcome, reportFailure);
			}, function (_) {
				return GameCarryRouterRuntime.rejectUnexpected(procedure.id, options.ctx.requestId, options.signal, reportFailure);
			});
		}catch (_g) {
			return Promise.reject((GameCarryRouterRuntime.isAborted(options.signal)) ? GameCarryRouterRuntime.cancelledError() : GameCarryRouterRuntime.reportUnexpected(procedure.id, options.ctx.requestId, reportFailure));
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
	const authenticated = t.middleware(function (options) {
		let context;
		const _g = options.ctx.authentication;
		switch (_g._hx_index) {
			case 0:
				throw new TRPCError({"code": "UNAUTHORIZED", "message": "Authentication is required."});
				break
			case 1:
				const principal = _g.principal;
				context = {"requestId": options.ctx.requestId, "principalId": principal.id};
				break
		};
		return options.next({"ctx": context});
	});
	const catalog = GameCarryProcedureCatalog.catalog();
	const deleteArchive = GameCarryProcedureCatalog.deleteArchive();
	const reportFailure = options.reportFailure;
	const archive = t.router({"catalog": t.procedure.use(authenticated).input(GameCarryRouterRuntime.inputParser(catalog.input)).output(GameCarryRouterRuntime.outputParser(catalog.output)).query(function (options) {
		return GameCarryRouterRuntime.invoke(catalog, handlers.catalog, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, reportFailure);
	}), "delete": t.procedure.use(authenticated).input(GameCarryRouterRuntime.inputParser(deleteArchive.input)).output(GameCarryRouterRuntime.outputParser(deleteArchive.output)).mutation(function (options) {
		return GameCarryRouterRuntime.invoke(deleteArchive, handlers.deleteArchive, {"ctx": options.ctx, "input": options.input, "signal": options.signal}, reportFailure);
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=GameCarryRouterFactory.js.map