package gamecarry.cloud.rpc;

import gamecarry.contracts.cloud.RpcIssue;

/** Bounded schema-authored reasons why an untrusted RPC value was rejected. */
typedef RpcValidationFailure = {
  final issues:Array<RpcIssue>;
}
