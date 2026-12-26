import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Explicit runtime contract for archive.delete output.
 */
export const DeleteArchiveReceiptRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema"] =
class DeleteArchiveReceiptRpcSchema extends Register.inherits() {
	[Register.new]() {
	}
	decode(raw) {
		return ExplicitRpcSchema.decode(raw, DeleteArchiveReceiptRpcSchema.readValue);
	}
	encode(value) {
		return ExplicitRpcSchema.encode(value, DeleteArchiveReceiptRpcSchema.readValue);
	}
	static readValue(raw) {
		const object = RpcSchemaSupport.record(raw, "$");
		return {"formatVersion": Register.unsafeCast(RpcSchemaSupport.exactString(object, "formatVersion", "$", "gamecarry.archive-delete-receipt@1")), "operationId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "operationId", "$"), "$.operationId"), "idempotencyKey": RpcSchemaSupport.idempotencyKey(RpcSchemaSupport.required(object, "idempotencyKey", "$"), "$.idempotencyKey"), "archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"), "expectedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "expectedManifestDigest", "$"), "$.expectedManifestDigest"), "observedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "observedManifestDigest", "$"), "$.observedManifestDigest"), "deleted": RpcSchemaSupport.bool(object, "deleted", "$"), "finishedAt": RpcSchemaSupport.utcTimestamp(RpcSchemaSupport.required(object, "finishedAt", "$"), "$.finishedAt")};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema"
	}
	static get __interfaces__() {
		return [RpcSchema]
	}
	get __class__() {
		return DeleteArchiveReceiptRpcSchema
	}
}


DeleteArchiveReceiptRpcSchema.instance = new DeleteArchiveReceiptRpcSchema()
//# sourceMappingURL=DeleteArchiveReceiptRpcSchema.js.map
