import {initTRPC, TRPCError} from "@trpc/server"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"

export function createProofRouter() {
	const contextBuilder = initTRPC.context();
	const t = contextBuilder.create();
	const parseString = function (raw) {
		const value = UnknownNarrow.string(raw);
		if (value == null) {
			throw new Error("Expected a string");
		};
		return value;
	};
	const $parseInt = function (raw) {
		const value = UnknownNarrow.int32(raw);
		if (value == null) {
			throw new Error("Expected a signed 32-bit integer");
		};
		return value;
	};
	const parseBool = function (raw) {
		const value = UnknownNarrow.bool(raw);
		if (value == null) {
			throw new Error("Expected a boolean");
		};
		return value;
	};
	const authenticated = t.middleware(function (options) {
		const principal = options.ctx.principal;
		if (principal == null) {
			throw new TRPCError({"code": "UNAUTHORIZED", "message": "Authentication required"});
		};
		const context = {"requestId": options.ctx.requestId, "principal": principal};
		return options.next({"ctx": context});
	});
	const archive = t.router({"catalog": t.procedure.use(authenticated).input(parseString).output(parseString).query(function (options) {
		return "" + options.input + ":" + options.ctx.requestId + ":" + options.ctx.principal;
	}), "delete": t.procedure.use(authenticated).input($parseInt).output(parseBool).mutation(function (options) {
		return options.input > 0;
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=RouterFactory.js.map
