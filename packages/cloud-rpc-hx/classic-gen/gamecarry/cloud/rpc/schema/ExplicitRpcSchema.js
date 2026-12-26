import {Outcome} from "../../../../tink/core/Outcome.js"
import {Exception} from "../../../../haxe/Exception.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Shared fail-closed execution for the four explicit product schemas.
 */
export const ExplicitRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.ExplicitRpcSchema"] =
class ExplicitRpcSchema {
	static decode(raw, reader) {
		try {
			return Outcome.Success(reader(raw));
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof RpcSchemaAbort)) {
				const abort = _g1;
				return Outcome.Failure({"issues": [abort.issue]});
			} else {
				return Outcome.Failure({"issues": [{"code": "validation.boundary", "path": "$", "message": "The value could not be inspected safely."}]});
			};
		};
	}
	static encode(value, reader) {
		const raw = value;
		const _g = ExplicitRpcSchema.decode(raw, reader);
		switch (_g._hx_index) {
			case 0:
				const trusted = _g.data;
				return Outcome.Success(trusted);
				break
			case 1:
				const failure = _g.failure;
				return Outcome.Failure(failure);
				break
		};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.ExplicitRpcSchema"
	}
	get __class__() {
		return ExplicitRpcSchema
	}
}

export const RpcSchemaAbort = Register.hxClasses()["gamecarry.cloud.rpc.schema.RpcSchemaAbort"] =
class RpcSchemaAbort extends Register.inherits() {
	[Register.new](issue) {
		this.issue = issue;
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.RpcSchemaAbort"
	}
	get __class__() {
		return RpcSchemaAbort
	}
}
RpcSchemaAbort.prototype.issue = null;

//# sourceMappingURL=ExplicitRpcSchema.js.map
