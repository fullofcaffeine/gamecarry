package gamecarry.mobile;

#if macro
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Path;
import haxe.macro.Context;
import gamecarry.contracts.ContractOrdering.compareStrings;
import sys.FileSystem;
import sys.io.File;
#end

class AppProgramMacro {
  /** The SHA-256 of the Haxe source of this build, as 64 hex digits. */
  public static macro function sourceDigest():haxe.macro.Expr {
    // `build.hxml` is two folders below the root of the repository.
    final root = Path.normalize(FileSystem.absolutePath("../.."));
    final files:Array<String> = [];
    for (classPath in Context.getClassPath()) {
      // The implicit working directory contains installed packages and build products.
      if (classPath == "" || classPath == ".")
        continue;
      final folder = Path.normalize(FileSystem.absolutePath(classPath));
      if (StringTools.startsWith(folder + "/", root + "/") && FileSystem.exists(folder))
        collect(folder, ".hx", files);
    }
    collect(root + "/haxe_libraries", ".hxml", files);
    files.push(root + "/packages/minecraft-bedrock-hx/manifest/minecraft-bedrock.json");
    final unique = [for (file in files) file => true];
    final sorted = [for (file in unique.keys()) file];
    sorted.sort(compareStrings);
    final all = new BytesBuffer();
    for (file in sorted) {
      // The name and the content, each with its length, so two lists cannot give the same bytes.
      final name = Bytes.ofString(file.substr(root.length + 1));
      final content = File.getBytes(file);
      all.addString('${name.length}:');
      all.add(name);
      all.addString('${content.length}:');
      all.add(content);
    }
    return macro $v{Sha256.make(all.getBytes()).toHex()};
  }

  #if macro
  static function collect(folder:String, extension:String, files:Array<String>):Void
    for (name in FileSystem.readDirectory(folder)) {
      final path = folder + "/" + name;
      if (FileSystem.isDirectory(path))
        collect(path, extension, files);
      else if (StringTools.endsWith(name, extension))
        files.push(path);
    }
  #end
}
