package gamecarry.contracts.cloud;

/** One bounded, schema-authored problem with an untrusted value. */
typedef RpcIssue = {
  final code:String;
  final path:String;
  final message:String;
}
