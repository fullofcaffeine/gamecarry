import {initTRPC} from "@trpc/server"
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
	const archive = t.router({"catalog": t.procedure.input(parseString).query(function (options) {
		const output = {"value": options.input, "requestId": options.ctx.requestId};
		return output;
	}), "delete": t.procedure.input($parseInt).mutation(function (options) {
		const output = {"accepted": options.input > 0, "requestId": options.ctx.requestId};
		return output;
	})});
	return t.router({"archive": archive});
}
//# sourceMappingURL=RouterFactory.js.map