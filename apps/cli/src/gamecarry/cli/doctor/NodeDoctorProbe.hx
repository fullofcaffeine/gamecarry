package gamecarry.cli.doctor;

import gamecarry.cli.doctor.DoctorTypes.DoctorDiagnostic;
import gamecarry.cli.doctor.DoctorTypes.DoctorProbeSnapshot;
import js.Node;

@:jsRequire("node:fs")
private extern class DoctorFs {
  static function mkdtempSync(prefix:String):String;
  static function writeFileSync(path:String, data:String, options:{flag:String, mode:Int}):Void;
  static function unlinkSync(path:String):Void;
  static function rmdirSync(path:String):Void;
}

@:jsRequire("node:os")
private extern class DoctorOs {
  static function tmpdir():String;
}

@:jsRequire("node:path")
private extern class DoctorPath {
  static function join(parts:haxe.extern.Rest<String>):String;
}

/** Checks only process/platform facts and a disposable temp file—never game data. */
class NodeDoctorProbe implements DoctorProbe {
  public function new() {}

  public function inspect():DoctorProbeSnapshot {
    final diagnostics:Array<DoctorDiagnostic> = [];
    final platform = Node.process.platform;
    final platformSupported = platform == "win32" || platform == "darwin" || platform == "linux";
    if (!platformSupported)
      diagnostics.push({
        code: "doctor.platform.unsupported",
        severity: Error,
        message: "This operating-system family is not supported by the current CLI build."
      });

    final writableTemp = checkWritableTemp(diagnostics);
    final nodeVersion = Node.process.versions.get("node");
    return {
      nodeVersion: nodeVersion == null ? "unknown" : nodeVersion,
      platform: platform,
      architecture: Node.process.arch,
      platformSupported: platformSupported,
      writableTemp: writableTemp,
      providers: [],
      diagnostics: diagnostics
    };
  }

  static function checkWritableTemp(diagnostics:Array<DoctorDiagnostic>):Bool {
    var directory:Null<String> = null;
    var file:Null<String> = null;
    try {
      final createdDirectory = DoctorFs.mkdtempSync(DoctorPath.join(DoctorOs.tmpdir(), "gamecarry-doctor-"));
      directory = createdDirectory;
      final createdFile = DoctorPath.join(createdDirectory, "writable.tmp");
      file = createdFile;
      DoctorFs.writeFileSync(createdFile, "ok", {flag: "wx", mode: 384});
      DoctorFs.unlinkSync(createdFile);
      file = null;
      DoctorFs.rmdirSync(createdDirectory);
      directory = null;
      return true;
    } catch (_:haxe.Exception) {
      if (file != null)
        try DoctorFs.unlinkSync(file) catch (_:haxe.Exception) {}
      if (directory != null)
        try DoctorFs.rmdirSync(directory) catch (_:haxe.Exception) {}
      diagnostics.push({
        code: "doctor.temp.unwritable",
        severity: Error,
        message: "The runtime could not create and remove a disposable file in its temporary directory."
      });
      return false;
    }
  }
}
