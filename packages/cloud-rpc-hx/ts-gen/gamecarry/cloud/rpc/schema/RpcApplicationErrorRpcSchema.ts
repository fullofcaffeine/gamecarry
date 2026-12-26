import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {RpcErrorDetail} from "../../../contracts/cloud/RpcErrorDetail.js"
import type {RpcIssue} from "../../../contracts/cloud/RpcIssue.js"

/**
 * Explicit runtime contract for a safe public application failure.
 */
export class RpcApplicationErrorRpcSchema extends Register.inherits() {
	constructor() {
		super();
	}
	declare static instance: RpcApplicationErrorRpcSchema;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	decode(raw: unknown): Outcome<RpcApplicationError, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, RpcApplicationErrorRpcSchema.readValue);
	}
	encode(value: RpcApplicationError): Outcome<unknown, RpcValidationFailure> {
		return ExplicitRpcSchema.encode(value, RpcApplicationErrorRpcSchema.readValue);
	}
	static readValue(raw: unknown): RpcApplicationError {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, "$");
		RpcSchemaSupport.exactString(object, "formatVersion", "$", "gamecarry.rpc-error@1");
		return {"formatVersion": Register.unsafeCast<'gamecarry.rpc-error@1'>("gamecarry.rpc-error@1"), "code": RpcApplicationErrorRpcSchema.readCode(object), "message": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "message", "$"), "$.message", 256), "retry": RpcApplicationErrorRpcSchema.readRetry(object), "details": RpcApplicationErrorRpcSchema.readDetails(object), "issues": RpcApplicationErrorRpcSchema.readIssues(object)};
	}
	static readCode(object: Readonly<Record<string, unknown>>): "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT" {
		const raw: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "code", "$"), "$.code", 64);
		switch (raw) {
			case "ARCHIVE_ACCESS_DENIED": {
				return "ARCHIVE_ACCESS_DENIED";
				break;
			}
			case "ARCHIVE_DELETE_FAILED": {
				return "ARCHIVE_DELETE_FAILED";
				break;
			}
			case "ARCHIVE_DIGEST_CONFLICT": {
				return "ARCHIVE_DIGEST_CONFLICT";
				break;
			}
			case "ARCHIVE_IDEMPOTENCY_CONFLICT": {
				return "ARCHIVE_IDEMPOTENCY_CONFLICT";
				break;
			}
			case "ARCHIVE_NOT_FOUND": {
				return "ARCHIVE_NOT_FOUND";
				break;
			}
			case "AUTH_REQUIRED": {
				return "AUTH_REQUIRED";
				break;
			}
			case "CATALOG_UNAVAILABLE": {
				return "CATALOG_UNAVAILABLE";
				break;
			}
			case "INTERNAL": {
				return "INTERNAL";
				break;
			}
			case "INVALID_INPUT": {
				return "INVALID_INPUT";
				break;
			}
			default: {
				return RpcSchemaSupport.reject("field.error-code", "$.code", "Expected a declared GameCarry RPC error code.");
			}
		};
	}
	static readRetry(object: Readonly<Record<string, unknown>>): "backoff" | "immediate" | "never" | "userAction" {
		const raw: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, "retry", "$"), "$.retry", 16);
		switch (raw) {
			case "backoff": {
				return "backoff";
				break;
			}
			case "immediate": {
				return "immediate";
				break;
			}
			case "never": {
				return "never";
				break;
			}
			case "userAction": {
				return "userAction";
				break;
			}
			default: {
				return RpcSchemaSupport.reject("field.retry", "$.retry", "Expected a declared retry instruction.");
			}
		};
	}
	static readDetails(object: Readonly<Record<string, unknown>>): RpcErrorDetail[] {
		const raw: unknown[] = RpcSchemaSupport.array(object, "details", "$", 16);
		const details: RpcErrorDetail[] = [];
		let _g: number = 0;
		const _g1: number = raw.length;
		while (_g < _g1) {
			const index: number = _g++;
			const path: string = "$.details[" + index + "]";
			const detail: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw[index], path);
			details.push({"key": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(detail, "key", path), "" + path + ".key", 64), "value": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(detail, "value", path), "" + path + ".value", 256)});
		};
		return details;
	}
	static readIssues(object: Readonly<Record<string, unknown>>): RpcIssue[] {
		const raw: unknown[] = RpcSchemaSupport.array(object, "issues", "$", 16);
		const issues: RpcIssue[] = [];
		let _g_1: number = 0;
		const _g1_1: number = raw.length;
		while (_g_1 < _g1_1) {
			const index: number = _g_1++;
			const path: string = "$.issues[" + index + "]";
			const issue: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw[index], path);
			issues.push({"code": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "code", path), "" + path + ".code", 64), "path": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "path", path), "" + path + ".path", 256), "message": RpcSchemaSupport.boundedString(RpcSchemaSupport.required(issue, "message", path), "" + path + ".message", 256)});
		};
		return issues;
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema"
	}
	static get __interfaces__(): Function[] {
		return [RpcSchema]
	}
	get __class__(): Function {
		return RpcApplicationErrorRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema", RpcApplicationErrorRpcSchema);


RpcApplicationErrorRpcSchema.instance = new RpcApplicationErrorRpcSchema()
//# sourceMappingURL=RpcApplicationErrorRpcSchema.ts.map
