import {RpcSchema} from "../RpcSchema.js"
import {ExplicitRpcSchema} from "./ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "./RpcSchemaSupport.js"
import {Register} from "../../../../genes/Register.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {Outcome} from "../../../../tink/core/Outcome.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Explicit runtime contract for archive.catalog input.
 */
export class CatalogInputRpcSchema extends Register.inherits() {
	constructor() {
		super();
	}
	declare static instance: CatalogInputRpcSchema;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	decode(raw: unknown): Outcome<CatalogInput, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, CatalogInputRpcSchema.readValue);
	}
	encode(value: CatalogInput): Outcome<unknown, RpcValidationFailure> {
		return ExplicitRpcSchema.encode(value, CatalogInputRpcSchema.readValue);
	}
	static readValue(raw: unknown): CatalogInput {
		const object: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(raw, "$");
		return {"cursor": RpcSchemaSupport.nullableString(object, "cursor", "$", 512), "limit": RpcSchemaSupport.intRange(object, "limit", "$", 1, 100)};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.CatalogInputRpcSchema"
	}
	static get __interfaces__(): Function[] {
		return [RpcSchema]
	}
	get __class__(): Function {
		return CatalogInputRpcSchema
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.CatalogInputRpcSchema", CatalogInputRpcSchema);


CatalogInputRpcSchema.instance = new CatalogInputRpcSchema()
//# sourceMappingURL=CatalogInputRpcSchema.ts.map
