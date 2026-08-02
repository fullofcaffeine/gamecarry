package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.CatalogArchive;
import gamecarry.contracts.cloud.CatalogPage;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Explicit runtime contract for archive.catalog output. */
@:keep
class CatalogPageRpcSchema implements RpcSchema<CatalogPage> {
  public static final instance = new CatalogPageRpcSchema();

  public function new() {}

  public function decode(raw:Unknown):Outcome<CatalogPage, RpcValidationFailure>
    return ExplicitRpcSchema.decode(raw, readValue);

  public function encode(value:CatalogPage):Outcome<Unknown, RpcValidationFailure>
    return ExplicitRpcSchema.encode(value, readValue);

  static function readValue(raw:Unknown):CatalogPage {
    final object = RpcSchemaSupport.record(raw, "$");
    final rawItems = RpcSchemaSupport.array(object, "items", "$", 100);
    final items:Array<CatalogArchive> = [];
    for (index in 0...rawItems.length)
      items.push(readArchive(rawItems.get(index), '$.items[$index]'));

    return {
      items: items,
      nextCursor: RpcSchemaSupport.nullableString(object, "nextCursor", "$", 512)
    };
  }

  static function readArchive(raw:Unknown, path:String):CatalogArchive {
    final object = RpcSchemaSupport.record(raw, path);
    return {
      archiveId: RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", path), '$path.archiveId'),
      manifestDigest: RpcSchemaSupport.digest(
        RpcSchemaSupport.required(object, "manifestDigest", path),
        '$path.manifestDigest'
      ),
      sizeBytes: RpcSchemaSupport.decimalBytes(RpcSchemaSupport.required(object, "sizeBytes", path), '$path.sizeBytes'),
      verifiedAt: RpcSchemaSupport.utcTimestamp(RpcSchemaSupport.required(object, "verifiedAt", path), '$path.verifiedAt')
    };
  }
}
