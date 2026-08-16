package gamecarry.cli;

import gamecarry.cli.OperationEventFormatter.OperationEventFormatResult;
import gamecarry.cli.doctor.DoctorFormatter;
import gamecarry.cli.doctor.DoctorService;
import gamecarry.cli.doctor.NodeDoctorProbe;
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

  /** Validates and renders one shared operation event. */
  @:command
  public function operationEvent(eventJson:String):Void {
    switch OperationEventFormatter.format(eventJson) {
      case Formatted(canonicalJson, human):
        Sys.println(json ? canonicalJson : human);
      case Rejected(code, message):
        Sys.println(json ? Json.stringify({code: code, message: message}) : '$code: $message');
        requestedExitCode = 2;
    }
  }

  @:defaultCommand
  public function help():Void {
    Sys.println(Cli.getDoc(this));
  }
}
