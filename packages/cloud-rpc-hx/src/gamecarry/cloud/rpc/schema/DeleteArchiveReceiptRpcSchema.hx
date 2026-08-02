package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.DeleteArchiveReceiptVersion;
import genes.Register;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Explicit runtime contract for archive.delete output. */
@:keep
class DeleteArchiveReceiptRpcSchema implements RpcSchema<DeleteArchiveReceipt> {
  public static final instance = new DeleteArchiveReceiptRpcSchema();

  public function new() {}

  public function decode(raw:Unknown):Outcome<DeleteArchiveReceipt, RpcValidationFailure>
    return ExplicitRpcSchema.decode(raw, readValue);

  public function encode(value:DeleteArchiveReceipt):Outcome<Unknown, RpcValidationFailure>
    return ExplicitRpcSchema.encode(value, readValue);

  static function readValue(raw:Unknown):DeleteArchiveReceipt {
    final object = RpcSchemaSupport.record(raw, "$");
    return {
      formatVersion: Register.unsafeCast(RpcSchemaSupport.exactString(
        object, "formatVersion", "$", DeleteArchiveReceiptVersion.V1
      )),
      operationId: RpcSchemaSupport.identifier(
        RpcSchemaSupport.required(object, "operationId", "$"),
        "$.operationId"
      ),
      idempotencyKey: RpcSchemaSupport.idempotencyKey(
        RpcSchemaSupport.required(object, "idempotencyKey", "$"),
        "$.idempotencyKey"
      ),
      archiveId: RpcSchemaSupport.identifier(RpcSchemaSupport.required(object, "archiveId", "$"), "$.archiveId"),
      expectedManifestDigest: RpcSchemaSupport.digest(
        RpcSchemaSupport.required(object, "expectedManifestDigest", "$"),
        "$.expectedManifestDigest"
      ),
      observedManifestDigest: RpcSchemaSupport.digest(
        RpcSchemaSupport.required(object, "observedManifestDigest", "$"),
        "$.observedManifestDigest"
      ),
      deleted: RpcSchemaSupport.bool(object, "deleted", "$"),
      finishedAt: RpcSchemaSupport.utcTimestamp(
        RpcSchemaSupport.required(object, "finishedAt", "$"),
        "$.finishedAt"
      )
    };
  }
}
