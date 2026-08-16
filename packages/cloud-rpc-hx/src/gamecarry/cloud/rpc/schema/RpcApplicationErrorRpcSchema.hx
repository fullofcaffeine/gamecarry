package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import gamecarry.contracts.cloud.RpcErrorDetail;
import gamecarry.contracts.cloud.RpcErrorFormatVersion;
import gamecarry.contracts.cloud.RpcIssue;
import gamecarry.contracts.cloud.RpcRetry;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Explicit runtime contract for a safe public application failure. */
@:keep
class RpcApplicationErrorRpcSchema
    implements RpcSchema<RpcApplicationError> {
  public static final instance = new RpcApplicationErrorRpcSchema();

  public function new() {}

  public function decode(raw:Unknown):Outcome<RpcApplicationError, RpcValidationFailure>
    return ExplicitRpcSchema.decode(raw, readValue);

  public function encode(value:RpcApplicationError):Outcome<Unknown, RpcValidationFailure>
    return ExplicitRpcSchema.encode(value, readValue);

  static function readValue(raw:Unknown):RpcApplicationError {
    final object = RpcSchemaSupport.record(raw, "$");
    RpcSchemaSupport.exactString(
      object,
      "formatVersion",
      "$",
      RpcErrorFormatVersion.V1
    );
    return {
      formatVersion: RpcErrorFormatVersion.V1,
      code: readCode(object),
      message: RpcSchemaSupport.boundedString(
        RpcSchemaSupport.required(object, "message", "$"),
        "$.message",
        256
      ),
      retry: readRetry(object),
      details: readDetails(object),
      issues: readIssues(object)
    };
  }

  static function readCode(object:SafeRpcRecord):RpcErrorCode {
    final raw = RpcSchemaSupport.boundedString(
      RpcSchemaSupport.required(object, "code", "$"),
      "$.code",
      64
    );
    return switch raw {
      case "INVALID_INPUT": RpcErrorCode.InvalidInput;
      case "AUTH_REQUIRED": RpcErrorCode.AuthRequired;
      case "ARCHIVE_ACCESS_DENIED": RpcErrorCode.ArchiveAccessDenied;
      case "CATALOG_UNAVAILABLE": RpcErrorCode.CatalogUnavailable;
      case "ARCHIVE_NOT_FOUND": RpcErrorCode.ArchiveNotFound;
      case "ARCHIVE_DIGEST_CONFLICT": RpcErrorCode.ArchiveDigestConflict;
      case "ARCHIVE_IDEMPOTENCY_CONFLICT": RpcErrorCode.ArchiveIdempotencyConflict;
      case "ARCHIVE_DELETE_FAILED": RpcErrorCode.ArchiveDeleteFailed;
      case "INTERNAL": RpcErrorCode.Internal;
      case _:
        RpcSchemaSupport.reject(
          "field.error-code",
          "$.code",
          "Expected a declared GameCarry RPC error code."
        );
    };
  }

  static function readRetry(object:SafeRpcRecord):RpcRetry {
    final raw = RpcSchemaSupport.boundedString(
      RpcSchemaSupport.required(object, "retry", "$"),
      "$.retry",
      16
    );
    return switch raw {
      case "never": RpcRetry.Never;
      case "immediate": RpcRetry.Immediate;
      case "backoff": RpcRetry.Backoff;
      case "userAction": RpcRetry.UserAction;
      case _:
        RpcSchemaSupport.reject(
          "field.retry",
          "$.retry",
          "Expected a declared retry instruction."
        );
    };
  }

  static function readDetails(object:SafeRpcRecord):Array<RpcErrorDetail> {
    final raw = RpcSchemaSupport.array(object, "details", "$", 16);
    final details:Array<RpcErrorDetail> = [];
    for (index in 0...raw.length) {
      final path = '$.details[$index]';
      final detail = RpcSchemaSupport.record(raw[index], path);
      details.push({
        key: RpcSchemaSupport.boundedString(
          RpcSchemaSupport.required(detail, "key", path),
          '$path.key',
          64
        ),
        value: RpcSchemaSupport.boundedString(
          RpcSchemaSupport.required(detail, "value", path),
          '$path.value',
          256
        )
      });
    }
    return details;
  }

  static function readIssues(object:SafeRpcRecord):Array<RpcIssue> {
    final raw = RpcSchemaSupport.array(object, "issues", "$", 16);
    final issues:Array<RpcIssue> = [];
    for (index in 0...raw.length) {
      final path = '$.issues[$index]';
      final issue = RpcSchemaSupport.record(raw[index], path);
      issues.push({
        code: RpcSchemaSupport.boundedString(
          RpcSchemaSupport.required(issue, "code", path),
          '$path.code',
          64
        ),
        path: RpcSchemaSupport.boundedString(
          RpcSchemaSupport.required(issue, "path", path),
          '$path.path',
          256
        ),
        message: RpcSchemaSupport.boundedString(
          RpcSchemaSupport.required(issue, "message", path),
          '$path.message',
          256
        )
      });
    }
    return issues;
  }
}
