package negative;

import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcServerBindings;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import js.lib.Error;

/** Proves an output parser fixes the Haxe resolver's exact result type. */
class WrongOutput {
  static function main():Void {
    final contextBuilder:TrpcContextBuilder<{final requestId:String;}> =
      TrpcServerBindings.context();
    final t = contextBuilder.create();

    function parseString(raw:Unknown):String {
      final value = UnknownNarrow.string(raw);
      if (value == null)
        throw new Error("string required");
      return value;
    }

    t.procedure
      .input(parseString)
      .output(parseString)
      .query(_ -> 42);
  }
}
