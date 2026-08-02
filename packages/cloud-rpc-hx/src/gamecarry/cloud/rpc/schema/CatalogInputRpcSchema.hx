package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.CatalogInput;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Explicit runtime contract for archive.catalog input. */
@:keep
class CatalogInputRpcSchema implements RpcSchema<CatalogInput> {
  public static final instance = new CatalogInputRpcSchema();

  public function new() {}

  public function decode(raw:Unknown):Outcome<CatalogInput, RpcValidationFailure>
    return ExplicitRpcSchema.decode(raw, readValue);

  public function encode(value:CatalogInput):Outcome<Unknown, RpcValidationFailure>
    return ExplicitRpcSchema.encode(value, readValue);

  static function readValue(raw:Unknown):CatalogInput {
    final object = RpcSchemaSupport.record(raw, "$");
    return {
      cursor: RpcSchemaSupport.nullableString(object, "cursor", "$", 512),
      limit: RpcSchemaSupport.intRange(object, "limit", "$", 1, 100)
    };
  }
}
