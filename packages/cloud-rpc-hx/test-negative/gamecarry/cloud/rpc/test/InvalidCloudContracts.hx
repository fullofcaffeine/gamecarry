package gamecarry.cloud.rpc.test;

import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.DeleteArchiveInput;

class InvalidCloudContracts {
  static function main():Void {
    final wrongLimit:CatalogInput = {cursor: null, limit: "25"};
    final missingDigest:DeleteArchiveInput = {
      archiveId: "archive-1",
      idempotencyKey: "550e8400-e29b-41d4-a716-446655440000"
    };
    trace([wrongLimit, missingDigest]);
  }
}
