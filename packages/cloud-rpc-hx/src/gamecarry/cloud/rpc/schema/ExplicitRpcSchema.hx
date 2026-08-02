package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.contracts.cloud.RpcIssue;
import genes.ts.Unknown;
import tink.core.Outcome;

/** Shared fail-closed execution for the four explicit product schemas. */
@:noCompletion
class ExplicitRpcSchema {
  public static function decode<T>(raw:Unknown, reader:Unknown->T):Outcome<T, RpcValidationFailure> {
    try {
      return Success(reader(raw));
    } catch (abort:RpcSchemaAbort) {
      return Failure({issues: [abort.issue]});
    } catch (_:Dynamic) {
      return Failure({
        issues: [{
          code: "validation.boundary",
          path: "$",
          message: "The value could not be inspected safely."
        }]
      });
    }
  }

  public static function encode<T>(value:T, reader:Unknown->T):Outcome<Unknown, RpcValidationFailure> {
    final raw = Unknown.fromBoundary(value);
    return switch decode(raw, reader) {
      // Return the freshly reconstructed value, not the caller-owned object.
      // This prevents unknown runtime fields from leaking onto the wire.
      case Success(trusted): Success(Unknown.fromBoundary(trusted));
      case Failure(failure): Failure(failure);
    };
  }
}

@:noCompletion
class RpcSchemaAbort {
  public final issue:RpcIssue;

  public function new(issue:RpcIssue) {
    this.issue = issue;
  }
}
