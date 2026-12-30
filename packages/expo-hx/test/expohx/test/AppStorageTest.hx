package expohx.test;

import expohx.document.AppStorage;
import expohx.document.AppStorage.AppFileFailure;
import expohx.document.AppStorage.AppFileResult;
import expohx.document.AppStorage.AppFolder;
import expohx.document.AppStorageHost;
import expohx.document.AppStorageHost.AppFileHandle;
import expohx.document.AppStorageHost.StoredFileFacts;
import expohx.document.DocumentTypes.LocalDocument;
import haxe.io.Bytes;
import js.lib.Uint8Array;

/** Tests the file rules with a host in memory that can fail at each call. */
class AppStorageTest {
  public static function run():Void {
    completeFile();
    namesAreOneSegment();
    nameThatIsTaken();
    nativeFailures();
    stoppedApplication();
    listAndRemove();
    otherFoldersAreUntouched();
  }

  static function otherFoldersAreUntouched():Void {
    final host = new MemoryHost();
    final folder = done(new AppStorage(host).folder("files"));
    for (name in ["b.gpb", "a 100%.mcworld"]) {
      final file = done(folder.create(name));
      file.append(Bytes.ofString(name));
      done(file.finish());
    }
    // An unfinished file and a file of another folder are not in the list.
    done(folder.create("c.gpb")).append(Bytes.ofString("c"));
    host.files["receipts/r.json"] = [1];
    final list = done(folder.list());
    assert(list.length == 2 && list[0].name == "a 100%.mcworld" && list[0].sizeBytes == 14 && list[1].name == "b.gpb",
      "The list of the finished files is wrong.");
    assert(host.openFiles == 1, "The list left a file open.");
    done(new AppStorage(host).openRead(list[1])).close();

    assert(is(folder.remove("missing.gpb"), Missing) && is(folder.remove("../receipts/r.json"), Missing)
      && is(folder.remove("unfinished/c.gpb"), Missing), "A file outside the folder was deleted.");
    assert(done(folder.remove("b.gpb")) && !folder.has("b.gpb") && done(folder.list()).length == 1, "The file was not deleted.");
    assert(host.files.exists("receipts/r.json") && host.files.exists("files/unfinished/c.gpb"), "Delete removed another file.");
    host.fail = "list";
    assert(is(folder.list(), NativeFailure), "A native error of the list was not reported.");
  }

  static function completeFile():Void {
    final host = new MemoryHost();
    final storage = new AppStorage(host);
    final folder = done(storage.folder("files"));
    final file = done(folder.create("Größe 100% #1?.bin"));
    assert(file.append(Bytes.ofString("abc")) == null && file.append(Bytes.ofString("def")) == null, "append");
    assert(!folder.has("Größe 100% #1?.bin"), "An unfinished file already had its name.");

    final check = done(file.openRead());
    assert(check.sizeBytes == 6 && done(check.read(2, 3)).toString() == "cde", "A read at a position is wrong.");
    assert(is(check.read(4, 3), SizeChanged) && is(check.read(-1, 1), SizeChanged), "A read outside the file was accepted.");
    for (offset in [Math.NaN, Math.POSITIVE_INFINITY, 1.5])
      assert(is(check.read(offset, 1), SizeChanged), "An invalid byte position was accepted.");
    final kept = done(check.read(0, 6));
    kept.set(0, 0);
    assert(done(check.read(0, 1)).toString() == "a", "The caller can change the bytes of the host.");
    check.close();
    check.close();
    assert(is(check.read(0, 1), FileClosed), "A closed file was read.");
    assert(file.append(Bytes.ofString("x")) == FileClosed, "A closed file accepted bytes.");

    final document = done(file.finish());
    assert(document.name == "Größe 100% #1?.bin" && document.sizeBytes == 6, "The finished file has wrong facts.");
    assert(folder.has(document.name) && host.openFiles == 0, "The finished file is missing, or a file is still open.");
    file.discard();
    assert(folder.has(document.name), "Discard deleted a finished file.");
    assert(is(file.finish(), FileClosed), "A file was finished twice.");
    done(storage.openRead(document)).close();
    done(folder.openRead(document.name)).close();
    host.files["files/" + document.name] = [1];
    assert(is(storage.openRead(document), SizeChanged), "A file with another size was opened.");
    assert(host.openFiles == 0, "A refused file stayed open.");
  }

  public static function finishedFile():LocalDocument
    return done(done(done(new AppStorage(new MemoryHost()).folder("files")).create("a")).finish());

  static function listAndRemove():Void {
    final host = new MemoryHost();
    final storage = new AppStorage(host);
    final folder = done(storage.folder("files", name -> StringTools.endsWith(name, ".txt") ? "text/plain" : null));
    assert(done(folder.list()).length == 0, "An empty folder has files.");
    final text = done(folder.create("b.txt"));
    text.append(Bytes.ofString("abc"));
    assert(done(text.finish()).mimeType == "text/plain", "The finished file has no MIME type.");
    done(done(folder.create("a.bin")).finish());
    done(folder.create("later"));
    final listed = done(folder.list());
    assert([for (file in listed) '${file.name} ${file.sizeBytes} ${file.mimeType}'].join(", ") == "a.bin 0 null, b.txt 3 text/plain",
      "The list of finished files is wrong.");
    done(storage.openRead(listed[1])).close();
    assert(is(folder.remove("later"), Missing) && is(folder.remove("unfinished"), Missing) && is(folder.remove("../files/a.bin"), Missing),
      "A name that is no finished file was deleted.");
    done(folder.remove("b.txt"));
    assert(is(folder.remove("b.txt"), Missing) && done(folder.list()).length == 1, "A file was not deleted.");
    host.fail = "list";
    assert(is(folder.list(), NativeFailure), "A failed list was hidden.");
  }

  static function namesAreOneSegment():Void {
    final host = new MemoryHost();
    final folder = done(new AppStorage(host).folder("files"));
    for (reserved in ["unfinished", "Unfinished", "UNFINISHED"]) {
      host.files["files/" + reserved] = [1];
      assert(!folder.has(reserved) && is(folder.openRead(reserved), Missing), "A reserved name was readable.");
      assert(is(folder.create(reserved), InvalidName), "A reserved name was writable.");
    }
    for (name in ["", ".", "..", "a/b", "a\\b", "../x", "a\nb", "a\x00", StringTools.rpad("", "ä", 128), "unfinished"])
      assert(is(folder.create(name), InvalidName), 'The name "$name" was accepted.');
    assert(is(new AppStorage(new MemoryHost()).folder("a/b"), InvalidName), "A path was accepted as a folder.");
  }

  static function nameThatIsTaken():Void {
    final host = new MemoryHost();
    final folder = done(new AppStorage(host).folder("files"));
    done(done(folder.create("a")).finish());
    assert(is(folder.create("a"), NameTaken), "A new file used a taken name.");
    // Another file gets the name while this file is unfinished.
    final late = done(folder.create("b"));
    host.files["files/b"] = [7];
    assert(is(late.finish(), NameTaken) && host.files["files/b"][0] == 7, "A file was replaced.");
    late.discard();
    assert(!host.files.exists("files/unfinished/b"), "A refused file was not deleted.");
  }

  static function nativeFailures():Void {
    final host = new MemoryHost();
    final storage = new AppStorage(host);
    final folder = done(storage.folder("files"));
    final file = done(folder.create("a"));
    host.fail = "append";
    assert(file.append(Bytes.alloc(4)) == NativeFailure, "A failed write was hidden.");
    host.free = 100;
    assert(file.append(Bytes.alloc(4)) == NoSpace, "A full device was not reported.");
    host.fail = "move";
    assert(is(file.finish(), NativeFailure), "A failed move was hidden.");
    host.fail = "create";
    assert(is(folder.create("b"), NoSpace), "A full device was not reported for a new file.");
    host.fail = "makeFolder";
    assert(is(storage.folder("more"), NativeFailure), "A failed folder was hidden.");
    host.fail = "openRead";
    assert(is(file.openRead(), NativeFailure), "A failed open was hidden.");
  }

  static function stoppedApplication():Void {
    final host = new MemoryHost();
    final folder = done(new AppStorage(host).folder("files"));
    done(done(folder.create("whole")).finish());
    done(folder.create("half")).append(Bytes.alloc(3));
    // The next start knows nothing about the open file.
    final next = done(new AppStorage(host).folder("files"));
    done(next.discardUnfinished());
    assert(next.has("whole") && !host.files.exists("files/unfinished/half"), "The cleanup is wrong.");
    done(next.create("half")).discard();
  }

  static function done<T>(result:AppFileResult<T>):T
    return switch result {
      case Done(value): value;
      case Failed(failure): throw 'An action failed with $failure.';
    };

  static function is<T>(result:AppFileResult<T>, expected:AppFileFailure):Bool
    return switch result {
      case Done(_): false;
      case Failed(failure): failure == expected;
    };

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

private class MemoryHost implements AppStorageHost {
  public final files:Map<String, Array<Int>> = [];
  public var fail = "";
  public var free = 1e12;
  public var openFiles = 0;

  public function new() {}

  public function makeFolder(_path:Array<String>):Void
    check("makeFolder");

  public function removeFolder(path:Array<String>):Void {
    check("removeFolder");
    final prefix = path.join("/") + "/";
    for (name in [for (name in files.keys()) name])
      if (StringTools.startsWith(name, prefix))
        files.remove(name);
  }

  public function exists(path:Array<String>):Bool
    return files.exists(path.join("/"));

  public function list(path:Array<String>):Array<StoredFileFacts> {
    check("list");
    final prefix = path.join("/") + "/";
    return [for (name => content in files)
      if (StringTools.startsWith(name, prefix) && name.indexOf("/", prefix.length) < 0)
        {name: name.substr(prefix.length), sizeBytes: content.length}];
  }

  public function uri(path:Array<String>):String
    return "file:///" + path.join("/");

  public function create(path:Array<String>):AppFileHandle {
    check("create");
    if (exists(path))
      throw "exists";
    files[path.join("/")] = [];
    return open(path.join("/"));
  }

  public function openRead(uri:String):AppFileHandle {
    check("openRead");
    return open(uri.substr("file:///".length));
  }

  public function move(from:Array<String>, to:Array<String>):Void {
    check("move");
    if (exists(to))
      throw "exists";
    files[to.join("/")] = files[from.join("/")];
    files.remove(from.join("/"));
  }

  public function remove(path:Array<String>):Void
    files.remove(path.join("/"));

  public function availableBytes():Float
    return free;

  function open(name:String):AppFileHandle {
    final content = files[name];
    if (content == null)
      throw "missing";
    openFiles++;
    return {
      size: () -> content.length,
      read: (position, length) -> {
        // A view in a larger buffer, as a native module can return it.
        final all = new Uint8Array([0].concat(content));
        all.subarray(Std.int(position) + 1, Std.int(position) + 1 + length);
      },
      append: bytes -> {
        check("append");
        for (index in 0...bytes.length)
          content.push(bytes[index]);
      },
      close: () -> openFiles--
    };
  }

  function check(action:String):Void
    if (fail == action)
      throw 'A native error with the path /private/$action.';
}
