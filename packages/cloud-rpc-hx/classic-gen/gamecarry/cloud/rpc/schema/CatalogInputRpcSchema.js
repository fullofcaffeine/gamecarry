import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Explicit runtime contract for archive.catalog input.
 */
export const CatalogInputRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.CatalogInputRpcSchema"] =
class CatalogInputRpcSchema extends Register.inherits() {
	[Register.new]() {
	}
	decode(raw) {
		return ExplicitRpcSchema.decode(raw, CatalogInputRpcSchema.readValue);
	}
	encode(value) {
		return ExplicitRpcSchema.encode(value, CatalogInputRpcSchema.readValue);
	}
	static readValue(raw) {
		const object = RpcSchemaSupport.record(raw, "$");
		return {"cursor": RpcSchemaSupport.nullableString(object, "cursor", "$", 512), "limit": RpcSchemaSupport.intRange(object, "limit", "$", 1, 100)};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.CatalogInputRpcSchema"
	}
	static get __interfaces__() {
		return [RpcSchema]
	}
	get __class__() {
		return CatalogInputRpcSchema
	}
}


CatalogInputRpcSchema.instance = new CatalogInputRpcSchema()
//# sourceMappingURL=CatalogInputRpcSchema.js.map
