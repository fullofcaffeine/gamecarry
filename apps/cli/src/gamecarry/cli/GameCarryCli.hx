package gamecarry.cli;

import haxe.Json;
import gamecarry.cli.doctor.DoctorFormatter;
import gamecarry.cli.doctor.DoctorService;
import gamecarry.cli.doctor.NodeDoctorProbe;
import tink.Cli;

typedef VersionReport = {
  final product:String;
  final schemaVersion:String;
  final version:String;
}

@:alias(false)
final class GameCarryCli {
  public var json:Bool = false;
  var requestedExitCode:Int = 0;

  public function new() {}

  public function exitCode():Int
    return requestedExitCode;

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

  @:command
  public function doctor():Void {
    final report = DoctorService.evaluate(new NodeDoctorProbe());
    Sys.println(json ? Json.stringify(report) : DoctorFormatter.human(report));
    requestedExitCode = report.exitCode;
  }

  @:defaultCommand
  public function help():Void {
    Sys.println(Cli.getDoc(this));
  }
}
