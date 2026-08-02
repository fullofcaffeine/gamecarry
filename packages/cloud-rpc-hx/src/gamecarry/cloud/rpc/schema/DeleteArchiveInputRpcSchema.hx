package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Explicit runtime contract for archive.delete input. */
@:keep
class DeleteArchiveInputRpcSchema implements RpcSchema<DeleteArchiveInput> {
  public static final instance = new DeleteArchiveInputRpcSchema();

  public function new() {}

  public function decode(raw:Unknown):Outcome<DeleteArchiveInput, RpcValidationFailure>
    return ExplicitRpcSchema.decode(raw, readValue);

  public function encode(value:DeleteArchiveInput):Outcome<Unknown, RpcValidationFailure>
    return ExplicitRpcSchema.encode(value, readValue);

  static function readValue(raw:Unknown):DeleteArchiveInput {
    final object = RpcSchemaSupport.record(raw, "$");
    return {
      archiveId: RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"),
      expectedManifestDigest: RpcSchemaSupport.digest(
        RpcSchemaSupport.required(object, "expectedManifestDigest", "$"),
        "$.expectedManifestDigest"
      ),
      idempotencyKey: RpcSchemaSupport.idempotencyKey(
        RpcSchemaSupport.required(object, "idempotencyKey", "$"),
        "$.idempotencyKey"
      )
    };
  }
}
