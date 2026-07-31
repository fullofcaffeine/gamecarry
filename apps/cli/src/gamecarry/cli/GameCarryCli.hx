package gamecarry.cli;

import haxe.Json;
import tink.Cli;

typedef VersionReport = {
  final product:String;
  final schemaVersion:String;
  final version:String;
}

@:alias(false)
final class GameCarryCli {
  public var json:Bool = false;

  public function new() {}

  @:command
  public function version():Void {
    final report:VersionReport = {
      product: "GameCarry",
      schemaVersion: "gamecarry.version@1",
      version: "0.0.0"
    };

    if (json) {
      Sys.println(Json.stringify(report));
      return;
    }

    Sys.println('${report.product} ${report.version}');
  }

  @:defaultCommand
  public function help():Void {
    Sys.println(Cli.getDoc(this));
  }
}
