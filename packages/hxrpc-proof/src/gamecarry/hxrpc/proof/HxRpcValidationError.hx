package gamecarry.hxrpc.proof;

/**
 * A stable validation error produced at an RPC trust boundary.
 *
 * The path tells a caller which value failed without echoing the rejected
 * value, which may contain private data.
 */
class HxRpcValidationError extends haxe.Exception {
  public final code:String;
  public final path:String;

  public function new(code:String, path:String, message:String) {
    this.code = code;
    this.path = path;
    super(message);
  }
}
