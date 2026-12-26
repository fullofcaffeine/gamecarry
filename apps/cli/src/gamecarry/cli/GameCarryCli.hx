package gamecarry.cli;

import gamecarry.cli.OperationEventFormatter.OperationEventFormatResult;
import gamecarry.cli.bundle.BackupCommand;
import gamecarry.cli.bundle.BundleCommands;
import gamecarry.cli.bundle.CommandOutput;
import gamecarry.cli.bundle.CommandOutput.bytes;
import gamecarry.cli.bundle.CommandOutput.count;
import gamecarry.cli.bundle.CommandOutput.printable;
import gamecarry.cli.bundle.CommandResult;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.LongWork;
import gamecarry.cli.bundle.Problems;
import gamecarry.cli.doctor.DoctorFormatter;
import gamecarry.cli.doctor.DoctorService;
import gamecarry.cli.doctor.NodeDoctorProbe;
import haxe.Json;
import js.lib.Promise as JsPromise;
import js.node.Path;
import tink.Cli;
import tink.cli.Rest;
import tink.core.Noise;
import tink.core.Promise;

typedef VersionReport = {
  final product:String;
  final schemaVersion:String;
  final version:String;
}

/**
 * GameCarry makes a checked backup of one Minecraft Bedrock world folder and
 * gives its files back.
 *
 * gamecarry backup "C:\path\to\world" --to "D:\Backups"
 * gamecarry inspect "D:\Backups\world.gpb"
 * gamecarry verify "D:\Backups\world.gpb"
 * gamecarry extract "D:\Backups\world.gpb" --to "D:\Returned" --name "World"
 */
@:alias(false)
final class GameCarryCli {
  /** Print one JSON object and no other text. */
  public var json:Bool = false;

  /** backup, extract: the existing folder that receives the result. */
  public var to:Null<String> = null;

  /** backup: a file name that ends with .gpb. extract: the name of the new folder. */
  public var name:Null<String> = null;

  /** Print this text. */
  @:flag("help")
  public var showHelp:Bool = false;

  var requestedExitCode:Int = 0;

  public function new() {}

  public function exitCode():Int
    return requestedExitCode;

  /** Print the version. */
  @:command
  public function version():Void {
    final report:VersionReport = {
      product: "GameCarry",
      schemaVersion: "gamecarry.version@1",
      version: DoctorService.VERSION
    };

    if (json) {
      Sys.println(Json.stringify(report));
      return;
    }

    Sys.println('${report.product} ${report.version}');
  }

  /** Check if GameCarry can work on this computer. */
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

  /** Copy one world folder into a new checked file. Options: --to, --name. */
  @:command
  public function backup(paths:Rest<String>):Promise<Noise> {
    final folder = to;
    final fileName = name;
    final usage = wrongPaths(paths, "backup <world-folder> --to <folder> [--name <file.gpb>]", folder != null);
    if (usage != null || folder == null)
      return finish("backup", Problem(usage ?? Problems.internal()), _ -> []);
    return long(work -> BackupCommand.run({world: paths[0], to: folder, name: fileName}, work), "backup", done -> [
      "backup: done. Every byte of the file was read again and is correct.",
      '  File:    ${printable(Path.join(Path.resolve(folder), done.file))}',
      '  Size:    ${done.sizeBytes == null ? "unknown" : bytes(done.sizeBytes)}',
      '  World:   ${count(Std.string(done.worldFiles), "file")}, ${bytes(done.worldBytes)}',
      '  Receipt: ${done.receiptFile}',
      '  SHA-256: ${done.bundleDigest.substr(7)}'
    ].concat(CommandOutput.notes("Please note:", done.warnings))
      .concat(CommandOutput.notes("Not in the backup:", done.notIncluded))
      .concat([for (entry in done.left) 'Still on the disk: ${printable(entry.name)}. ${entry.message}'])
      .concat(["GameCarry did not change the world. Keep a copy of the file on another disk."]));
  }

  /** List the content of a backup file. This does not check it. */
  @:command
  public function inspect(paths:Rest<String>):Promise<Noise> {
    final usage = wrongPaths(paths, "inspect <file.gpb>", noOptions());
    if (usage != null)
      return finish("inspect", Problem(usage), _ -> []);
    return guard(() -> BundleCommands.inspect(paths[0]), "inspect", listing -> [
      "inspect: this is only the list in the file. GameCarry did not check the content.",
      '  File:    ${printable(listing.file)}, ${bytes(listing.sizeBytes)}',
      '  Made at: ${printable(listing.createdAt)}',
      '  Made by: GameCarry ${printable(listing.programVersion)}, program ${listing.programDigest}'
    ].concat([for (item in listing.items) '  Item:    ${printable(item.name)} (${printable(item.kind)})'])
      .concat(['Content: ${count(Std.string(listing.files.length), "file")}, ${bytes(listing.totalBytes)}'])
      .concat([for (file in listing.files) '  ${printable(file.path)} (${bytes(file.sizeBytes)})'])
      .concat(CommandOutput.notes("Please note:", listing.warnings))
      .concat(CommandOutput.notes("Not in the backup:", listing.notIncluded))
      .concat(["To check every byte, use gamecarry verify."]));
  }

  /** Check every byte of a backup file, and store a receipt next to it. */
  @:command
  public function verify(paths:Rest<String>):Promise<Noise> {
    final usage = wrongPaths(paths, "verify <file.gpb>", noOptions());
    if (usage != null)
      return finish("verify", Problem(usage), _ -> []);
    return long(work -> BundleCommands.verify(paths[0], work), "verify", done -> [
      "verify: the backup is good. Every byte matches the list in the file.",
      '  File:    ${printable(done.file)}, ${bytes(done.sizeBytes)}',
      '  Content: ${count(done.entries, "file")}, ${bytes(done.payloadBytes)}',
      '  Receipt: ${done.receiptFile}',
      '  SHA-256: ${done.bundleDigest.substr(7)}',
      "This check does not start Minecraft. It does not prove that Minecraft can open the world."
    ]);
  }

  /** Put the files of a backup into a new folder. Not a restore into Minecraft. Options: --to, --name. */
  @:command
  public function extract(paths:Rest<String>):Promise<Noise> {
    final parent = to;
    final folder = name;
    final usage = wrongPaths(paths, "extract <file.gpb> --to <parent-folder> --name <new-folder>",
      parent != null && folder != null);
    if (usage != null || parent == null || folder == null)
      return finish("extract", Problem(usage ?? Problems.internal()), _ -> []);
    return long(work -> BundleCommands.extract({file: paths[0], to: parent, name: folder}, work), "extract", done -> [
      "extract: done. The files are in a new folder.",
      '  Folder:  ${printable(Path.join(Path.resolve(parent), done.folder))}',
      '  Content: ${count(Std.string(done.files), "file")} in ${count(Std.string(done.folders), "folder")}, ${bytes(done.totalBytes)}',
      '  Receipt: ${done.receiptFile}'
    ].concat(CommandOutput.notes("Not in the backup, so not in the folder:", done.notIncluded))
      .concat([
        "This is not a restore. GameCarry did not put the world into Minecraft.",
        "Next: compare the folder with the world that you backed up. Keep that world, because this version "
          + "has no tested way back into Minecraft."
      ]));
  }

  /** Delete one unfinished file of GameCarry. Its name ends with .partial. */
  @:command
  public function deletePartial(paths:Rest<String>):Promise<Noise> {
    final usage = wrongPaths(paths, "deletePartial <file.partial>", noOptions());
    if (usage != null)
      return finish("deletePartial", Problem(usage), _ -> []);
    return guard(() -> BundleCommands.deletePartial(paths[0]), "deletePartial", done ->
      ['deletePartial: deleted ${printable(done.file)} (${bytes(done.sizeBytes)}).']);
  }

  @:defaultCommand
  public function help(unknown:Rest<String>):Void {
    if (unknown.length > 0 && unknown[0] != "help")
      refuse("This command does not exist.", "Use gamecarry --help to see every command.");
    else
      Sys.println(Cli.getDoc(this));
  }

  /** Reports a command line that the parser refused. */
  public function refuse(message:String, advice:String):Void
    finish("commandLine", Problem(Problems.usage(message, advice)), _ -> []);

  function noOptions():Bool
    return to == null && name == null;

  /** One path is right. Two or more usually mean a path with spaces and no quotation marks. */
  function wrongPaths(paths:Rest<String>, form:String, optionsFit:Bool):Null<CommandProblem> {
    final expected = 'Use: gamecarry $form';
    if (paths.length > 1)
      return Problems.usage("The command has more than one path.", 'Put quotation marks around a path with spaces. $expected');
    for (value in [to, name])
      if (value != null && (value == "" || StringTools.startsWith(value, "--")))
        return Problems.usage("An option has no value.", expected);
    return paths.length == 1 && paths[0] != "" && optionsFit
      ? null
      : Problems.usage("The command is not complete, or an option does not belong to it.", expected);
  }

  /** Runs work that shows its progress and that Ctrl+C can stop. */
  function long<T>(run:LongWork->JsPromise<CommandResult<T>>, command:String, human:T->Array<String>):Promise<Noise> {
    final work = new LongWork(json);
    return guard(() -> run(work).then(result -> {
      work.finish();
      return result;
    }, error -> {
      work.finish();
      return JsPromise.reject(error);
    }), command, human);
  }

  /** An unexpected error must not print a path, and must not look like success. */
  function guard<T>(run:Void->JsPromise<CommandResult<T>>, command:String, human:T->Array<String>):Promise<Noise>
    return new JsPromise<Noise>((resolve, _reject) -> resolve(Noise)).then(_ -> run())
      .then(result -> finish(command, result, human))
      .catchError(_ -> finish(command, Problem(Problems.internal()), human));

  function finish<T>(command:String, result:CommandResult<T>, human:T->Array<String>):Noise {
    requestedExitCode = switch result {
      case Completed(_): 0;
      case Problem(problem): problem.status.exitCode();
    };
    Sys.println(json ? CommandOutput.json('gamecarry.$command@1', result) : switch result {
      case Completed(value): human(value).join("\n");
      case Problem(problem): CommandOutput.problem(command, problem).join("\n");
    });
    return Noise;
  }
}
