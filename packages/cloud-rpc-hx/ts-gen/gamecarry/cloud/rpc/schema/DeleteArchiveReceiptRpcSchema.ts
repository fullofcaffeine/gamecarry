import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Explicit runtime contract for archive.delete output.
 */
export class DeleteArchiveReceiptRpcSchema extends Register.inherits() {
	constructor() {
		super();
	}
	declare static instance: DeleteArchiveReceiptRpcSchema;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	decode(raw: unknown): Outcome<DeleteArchiveReceipt, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, DeleteArchiveReceiptRpcSchema.readValue);
	}
	encode(value: DeleteArchiveReceipt): Outcome<unknown, RpcValidationFailure> {
		return ExplicitRpcSchema.encode(value, DeleteArchiveReceiptRpcSchema.readValue);
	}
	static readValue(raw: unknown): DeleteArchiveReceipt {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, "$");
		return {"formatVersion": Register.unsafeCast(RpcSchemaSupport.exactString(object, "formatVersion", "$", "gamecarry.archive-delete-receipt@1")), "operationId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "operationId", "$"), "$.operationId"), "idempotencyKey": RpcSchemaSupport.idempotencyKey(RpcSchemaSupport.required(object, "idempotencyKey", "$"), "$.idempotencyKey"), "archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"), "expectedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "expectedManifestDigest", "$"), "$.expectedManifestDigest"), "observedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "observedManifestDigest", "$"), "$.observedManifestDigest"), "deleted": RpcSchemaSupport.bool(object, "deleted", "$"), "finishedAt": RpcSchemaSupport.utcTimestamp(RpcSchemaSupport.required(object, "finishedAt", "$"), "$.finishedAt")};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema"
	}
	static get __interfaces__(): Function[] {
		return [RpcSchema]
	}
	get __class__(): Function {
		return DeleteArchiveReceiptRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema", DeleteArchiveReceiptRpcSchema);


DeleteArchiveReceiptRpcSchema.instance = new DeleteArchiveReceiptRpcSchema()
//# sourceMappingURL=DeleteArchiveReceiptRpcSchema.ts.map
