package gamecarry.contracts.cloud;

/**
 * Safe versioned application failure.
 *
 * Native errors, stacks, paths, provider payloads, credentials, and arbitrary
 * values deliberately have no place in this wire shape.
 */
typedef RpcApplicationError = {
  final formatVersion:RpcErrorFormatVersion;
  final code:RpcErrorCode;
  final message:String;
  final retry:RpcRetry;
  final details:Array<RpcErrorDetail>;
  final issues:Array<RpcIssue>;
}
