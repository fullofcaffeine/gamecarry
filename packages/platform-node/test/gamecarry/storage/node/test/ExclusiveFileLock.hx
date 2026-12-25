package gamecarry.storage.node.test;

import js.lib.Promise;
import js.node.Buffer;

@:ts.type("import('node:child_process').ChildProcessWithoutNullStreams")
private extern class LockProcess {
  final stdout:LockOutput;
  final stdin:LockInput;
  @:native("once") function onceExit(event:String, listener:()->Void):LockProcess;
  @:native("once") function onceError(event:String, listener:js.lib.Error->Void):LockProcess;
}

@:ts.type("import('node:stream').Readable")
private extern class LockOutput {
  @:native("on") function onData(event:String, listener:Buffer->Void):LockOutput;
}

@:ts.type("import('node:stream').Writable")
private extern class LockInput {
  function write(text:String):Bool;
  function end(text:String):Void;
}

@:jsRequire("node:child_process")
private extern class LockChildProcess {
  static function spawn(command:String, args:Array<String>):LockProcess;
}

/**
 * Another real Windows process that holds one file open and shares it with
 * nobody. This is how a running game can hold its database files.
 *
 * macOS and Linux have no equal rule: a program there cannot stop a normal
 * read of an open file. The callers skip this case on those systems.
 */
class ExclusiveFileLock {
  public static function available():Bool
    return js.Node.process.platform == "win32";

  /** Runs `use` while the other process holds `path`, then waits for its end. */
  public static function during<T>(path:String, use:()->Promise<T>):Promise<T>
    return hold(path).then(holder -> {
      final ended = new Promise((resolve, _reject) -> holder.onceExit("exit", () -> resolve(true)));
      final release = () -> {
        holder.stdin.end("\n");
        return ended;
      };
      return Promise.resolve(true).then(_ -> use()).then(value -> release().then(_ -> value), problem -> release().then(_ -> {
        throw problem;
      }));
    });

  static function hold(path:String):Promise<LockProcess>
    return new Promise((resolve, reject) -> {
      // The path travels through standard input, so it is never PowerShell code.
      // Base64 keeps every letter, whatever code page the console uses.
      final holder = LockChildProcess.spawn("powershell", ["-NoProfile", "-NonInteractive", "-Command",
        "$p=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadLine()));$f=[IO.File]::Open($p,'Open','ReadWrite','None');"
        + "'LOCKED';[Console]::In.ReadLine()|Out-Null;$f.Close()"]);
      holder.onceError("error", _ -> reject("the locking process did not start"));
      holder.stdin.write(Buffer.from(path, "utf8").toString("base64") + "\n");
      var text = "";
      holder.stdout.onData("data", data -> {
        text += data.toString();
        if (text.indexOf("LOCKED") >= 0)
          resolve(holder);
      });
      holder.onceExit("exit", () -> reject("the locking process ended before it held the file"));
    });
}
