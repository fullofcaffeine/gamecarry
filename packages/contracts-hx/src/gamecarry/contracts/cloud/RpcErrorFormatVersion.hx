package gamecarry.contracts.cloud;

@:ts.type("'gamecarry.rpc-error@1'")
enum abstract RpcErrorFormatVersion(String) to String {
  final V1 = "gamecarry.rpc-error@1";
}
