package gamecarry.contracts.cloud;

enum abstract RpcRetry(String) to String {
  final Never = "never";
  final Immediate = "immediate";
  final Backoff = "backoff";
  final UserAction = "userAction";
}
