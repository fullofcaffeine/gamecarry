import {Outcome} from "../../../../tink/core/Outcome.js"
import {Exception} from "../../../../haxe/Exception.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {RpcIssue} from "../../../contracts/cloud/RpcIssue.js"

/**
 * Shared fail-closed execution for the four explicit product schemas.
 */
export class ExplicitRpcSchema {
	static decode<T>(raw: unknown, reader: ((arg0: unknown) => T)): Outcome<T, RpcValidationFailure> {
		try {
			return Outcome.Success<T, RpcValidationFailure>(reader(raw));
		}catch (_g) {
			const _g1: {} | null | undefined = Exception.caught(_g).unwrap();
			if (((_g1) instanceof RpcSchemaAbort)) {
				const abort: RpcSchemaAbort = _g1;
				return Outcome.Failure<T, RpcValidationFailure>({"issues": [abort.issue]});
			} else {
				return Outcome.Failure<T, RpcValidationFailure>({"issues": [{"code": "validation.boundary", "path": "$", "message": "The value could not be inspected safely."}]});
			};
		};
	}
	static encode<T>(value: T, reader: ((arg0: unknown) => T)): Outcome<unknown, RpcValidationFailure> {
		const raw: unknown = value;
		const _g_1: Outcome<T, RpcValidationFailure> = ExplicitRpcSchema.decode(raw, reader);
		switch (_g_1._hx_index) {
			case 0: {
				const trusted: T = _g_1.data;
				return Outcome.Success<unknown, RpcValidationFailure>(trusted);
				break;
			}
			case 1: {
				const failure: RpcValidationFailure = _g_1.failure;
				return Outcome.Failure<unknown, RpcValidationFailure>(failure);
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.ExplicitRpcSchema"
	}
	get __class__(): Function {
		return ExplicitRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.ExplicitRpcSchema", ExplicitRpcSchema);

export class RpcSchemaAbort extends Register.inherits() {
	constructor(issue: RpcIssue) {
		super(issue);
	}
	declare issue: RpcIssue;
	[Register.new](...args: never[]): void;
	[Register.new](issue: RpcIssue): void {
		this.issue = issue;
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.RpcSchemaAbort"
	}
	get __class__(): Function {
		return RpcSchemaAbort
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.RpcSchemaAbort", RpcSchemaAbort);

Register.seedProtoField(RpcSchemaAbort, "issue");

//# sourceMappingURL=ExplicitRpcSchema.ts.map
