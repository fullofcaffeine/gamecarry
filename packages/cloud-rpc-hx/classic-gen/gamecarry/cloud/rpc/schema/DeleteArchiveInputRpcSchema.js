import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Explicit runtime contract for archive.delete input.
 */
export const DeleteArchiveInputRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema"] =
class DeleteArchiveInputRpcSchema extends Register.inherits() {
	[Register.new]() {
	}
	decode(raw) {
		return ExplicitRpcSchema.decode(raw, DeleteArchiveInputRpcSchema.readValue);
	}
	encode(value) {
		return ExplicitRpcSchema.encode(value, DeleteArchiveInputRpcSchema.readValue);
	}
	static readValue(raw) {
		const object = RpcSchemaSupport.record(raw, "$");
		return {"archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"), "expectedManifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "expectedManifestDigest", "$"), "$.expectedManifestDigest"), "idempotencyKey": RpcSchemaSupport.idempotencyKey(RpcSchemaSupport.required(object, "idempotencyKey", "$"), "$.idempotencyKey")};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema"
	}
	static get __interfaces__() {
		return [RpcSchema]
	}
	get __class__() {
		return DeleteArchiveInputRpcSchema
	}
}


DeleteArchiveInputRpcSchema.instance = new DeleteArchiveInputRpcSchema()
//# sourceMappingURL=DeleteArchiveInputRpcSchema.js.map
