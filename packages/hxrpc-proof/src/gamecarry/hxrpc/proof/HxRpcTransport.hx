package gamecarry.hxrpc.proof;

/**
 * The one deliberately untyped transport seam.
 *
 * Its implementation uses the official tRPC client. Trusted Haxe code never
 * observes its Dynamic response directly; ArchiveClient validates first.
 */
interface HxRpcTransport {
  public function query(path:String, input:Dynamic):js.lib.Promise<Dynamic>;
  public function mutation(path:String, input:Dynamic):js.lib.Promise<Dynamic>;
}
