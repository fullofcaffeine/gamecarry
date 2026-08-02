import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {CatalogArchive} from "../../../contracts/cloud/CatalogArchive.js"

/**
 * Explicit runtime contract for archive.catalog output.
 */
export class CatalogPageRpcSchema extends Register.inherits() {
	constructor() {
		super();
	}
	declare static instance: CatalogPageRpcSchema;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	decode(raw: unknown): Outcome<CatalogPage, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, CatalogPageRpcSchema.readValue);
	}
	encode(value: CatalogPage): Outcome<unknown, RpcValidationFailure> {
		return ExplicitRpcSchema.encode(value, CatalogPageRpcSchema.readValue);
	}
	static readValue(raw: unknown): CatalogPage {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, "$");
		const rawItems: readonly unknown[] = RpcSchemaSupport.array(object, "items", "$", 100);
		const items: CatalogArchive[] = [];
		let _g: number = 0;
		const _g1: number = rawItems.length;
		while (_g < _g1) {
			const index: number = _g++;
			items.push(CatalogPageRpcSchema.readArchive(rawItems[index], "$.items[" + index + "]"));
		};
		return {"items": items, "nextCursor": RpcSchemaSupport.nullableString(object, "nextCursor", "$", 512)};
	}
	static readArchive(raw: unknown, path: string): CatalogArchive {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, path);
		return {"archiveId": RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", path), "" + path + ".archiveId"), "manifestDigest": RpcSchemaSupport.digest(RpcSchemaSupport.required(object, "manifestDigest", path), "" + path + ".manifestDigest"), "sizeBytes": RpcSchemaSupport.decimalBytes(RpcSchemaSupport.required(object, "sizeBytes", path), "" + path + ".sizeBytes"), "verifiedAt": RpcSchemaSupport.utcTimestamp(RpcSchemaSupport.required(object, "verifiedAt", path), "" + path + ".verifiedAt")};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.CatalogPageRpcSchema"
	}
	static get __interfaces__(): Function[] {
		return [RpcSchema]
	}
	get __class__(): Function {
		return CatalogPageRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.CatalogPageRpcSchema", CatalogPageRpcSchema);


CatalogPageRpcSchema.instance = new CatalogPageRpcSchema()
//# sourceMappingURL=CatalogPageRpcSchema.ts.map