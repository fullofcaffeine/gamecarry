import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Explicit runtime contract for a safe public application failure.
 */
export const RpcApplicationErrorRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema"] =
class RpcApplicationErrorRpcSchema extends Register.inherits() {
	[Register.new]() {
	}
	decode(raw) {
		return ExplicitRpcSchema.decode(raw, RpcApplicationErrorRpcSchema.readValue);
	}
	encode(value) {
		return ExplicitRpcSchema.encode(value, RpcApplicationErrorRpcSchema.readValue);
	}
	static readValue(raw) {
		const object = RpcSchemaSupport.record(raw, "$");
		RpcSchemaSupport.exactString(object, "formatVersion", "$", "gamecarry.rpc-error@1");
		return {"formatVersion": "gamecarry.rpc-error@1", "code": RpcApplicationErrorRpcSchema.readCode(object), "message": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "message", "$"), "$.message", 256), "retry": RpcApplicationErrorRpcSchema.readRetry(object), "details": RpcApplicationErrorRpcSchema.readDetails(object), "issues": RpcApplicationErrorRpcSchema.readIssues(object)};
	}
	static readCode(object) {
		const raw = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "code", "$"), "$.code", 64);
		switch (raw) {
			case "ARCHIVE_ACCESS_DENIED":
				return "ARCHIVE_ACCESS_DENIED";
				break
			case "ARCHIVE_DELETE_FAILED":
				return "ARCHIVE_DELETE_FAILED";
				break
			case "ARCHIVE_DIGEST_CONFLICT":
				return "ARCHIVE_DIGEST_CONFLICT";
				break
			case "ARCHIVE_IDEMPOTENCY_CONFLICT":
				return "ARCHIVE_IDEMPOTENCY_CONFLICT";
				break
			case "ARCHIVE_NOT_FOUND":
				return "ARCHIVE_NOT_FOUND";
				break
			case "AUTH_REQUIRED":
				return "AUTH_REQUIRED";
				break
			case "CATALOG_UNAVAILABLE":
				return "CATALOG_UNAVAILABLE";
				break
			case "INTERNAL":
				return "INTERNAL";
				break
			case "INVALID_INPUT":
				return "INVALID_INPUT";
				break
			default:
			return RpcSchemaSupport.reject("field.error-code", "$.code", "Expected a declared GameCarry RPC error code.");
		};
	}
	static readRetry(object) {
		const raw = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "retry", "$"), "$.retry", 16);
		switch (raw) {
			case "backoff":
				return "backoff";
				break
			case "immediate":
				return "immediate";
				break
			case "never":
				return "never";
				break
			case "userAction":
				return "userAction";
				break
			default:
			return RpcSchemaSupport.reject("field.retry", "$.retry", "Expected a declared retry instruction.");
		};
	}
	static readDetails(object) {
		const raw = RpcSchemaSupport.array(object, "details", "$", 16);
		const details = [];
		let _g = 0;
		const _g1 = raw.length;
		while (_g < _g1) {
			const index = _g++;
			const path = "$.details[" + index + "]";
			const detail = RpcSchemaSupport.record(raw[index], path);
			details.push({"key": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(detail, "key", path), "" + path + ".key", 64), "value": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(detail, "value", path), "" + path + ".value", 256)});
		};
		return details;
	}
	static readIssues(object) {
		const raw = RpcSchemaSupport.array(object, "issues", "$", 16);
		const issues = [];
		let _g = 0;
		const _g1 = raw.length;
		while (_g < _g1) {
			const index = _g++;
			const path = "$.issues[" + index + "]";
			const issue = RpcSchemaSupport.record(raw[index], path);
			issues.push({"code": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "code", path), "" + path + ".code", 64), "path": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "path", path), "" + path + ".path", 256), "message": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "message", path), "" + path + ".message", 256)});
		};
		return issues;
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema"
	}
	static get __interfaces__() {
		return [RpcSchema]
	}
	get __class__() {
		return RpcApplicationErrorRpcSchema
	}
}


RpcApplicationErrorRpcSchema.instance = new RpcApplicationErrorRpcSchema()
//# sourceMappingURL=RpcApplicationErrorRpcSchema.js.map
