import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Explicit runtime contract for archive.delete input.
 */
export class DeleteArchiveInputRpcSchema extends Register.inherits() {
	constructor() {
		super();
	}
	declare static instance: DeleteArchiveInputRpcSchema;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	decode(raw: unknown): Outcome<DeleteArchiveInput, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, DeleteArchiveInputRpcSchema.readValue);
	}
	encode(value: DeleteArchiveInput): Outcome<unknown, RpcValidationFailure> {
		return ExplicitRpcSchema.encode(value, DeleteArchiveInputRpcSchema.readValue);
	}
	static readValue(raw: unknown): DeleteArchiveInput {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, "$");
		return {"archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"), "expectedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "expectedManifestDigest", "$"), "$.expectedManifestDigest"), "idempotencyKey": RpcSchemaSupport.idempotencyKey(RpcSchemaSupport.required(object, "idempotencyKey", "$"), "$.idempotencyKey")};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema"
	}
	static get __interfaces__(): Function[] {
		return [RpcSchema]
	}
	get __class__(): Function {
		return DeleteArchiveInputRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema", DeleteArchiveInputRpcSchema);


DeleteArchiveInputRpcSchema.instance = new DeleteArchiveInputRpcSchema()
//# sourceMappingURL=DeleteArchiveInputRpcSchema.ts.map
