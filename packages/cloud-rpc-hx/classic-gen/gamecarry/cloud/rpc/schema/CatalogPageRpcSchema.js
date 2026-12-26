import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Explicit runtime contract for archive.catalog output.
 */
export const CatalogPageRpcSchema = Register.hxClasses()["gamecarry.cloud.rpc.schema.CatalogPageRpcSchema"] =
class CatalogPageRpcSchema extends Register.inherits() {
	[Register.new]() {
	}
	decode(raw) {
		return ExplicitRpcSchema.decode(raw, CatalogPageRpcSchema.readValue);
	}
	encode(value) {
		return ExplicitRpcSchema.encode(value, CatalogPageRpcSchema.readValue);
	}
	static readValue(raw) {
		const object = RpcSchemaSupport.record(raw, "$");
		const rawItems = RpcSchemaSupport.array(object, "items", "$", 100);
		const items = [];
		let _g = 0;
		const _g1 = rawItems.length;
		while (_g < _g1) {
			const index = _g++;
			items.push(CatalogPageRpcSchema.readArchive(rawItems[index], "$.items[" + index + "]"));
		};
		return {"items": items, "nextCursor": RpcSchemaSupport.nullableString(object, "nextCursor", "$", 512)};
	}
	static readArchive(raw, path) {
		const object = RpcSchemaSupport.record(raw, path);
		return {"archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", path), "" + path + ".archiveId"), "manifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "manifestDigest", path), "" + path + ".manifestDigest"), "sizeBytes": RpcSchemaSupport.decimalBytes(RpcSchemaSupport.required(object, "sizeBytes", path), "" + path + ".sizeBytes"), "verifiedAt": RpcSchemaSupport.utcTimestamp(RpcSchemaSupport.required(object, "verifiedAt", path), "" + path + ".verifiedAt")};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.CatalogPageRpcSchema"
	}
	static get __interfaces__() {
		return [RpcSchema]
	}
	get __class__() {
		return CatalogPageRpcSchema
	}
}


CatalogPageRpcSchema.instance = new CatalogPageRpcSchema()
//# sourceMappingURL=CatalogPageRpcSchema.js.map
