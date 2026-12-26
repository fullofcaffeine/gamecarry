package gamecarry.cli.bundle;

import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.StorageObjectNames;
import js.lib.Promise;
import js.node.Crypto;
import js.node.Path;
import tink.core.Outcome;

/** One file that the person named, as an object of the folder that holds it. */
typedef BundleFile = {
  final store:LocalFilesystemStore;
  final object:StorageObjectRef;
  final sizeBytes:String;
}

class BundleFiles {
  public static inline final PROVIDER = "local-folder";

  /** Finds the file. It does not say that the file is a bundle. */
  public static function open(path:String):Promise<Outcome<BundleFile, CommandProblem>> {
    final absolute = Path.resolve(path);
    final object = reference(Path.basename(absolute));
    return LocalFilesystemStore.open(PROVIDER, Path.dirname(absolute)).then(opened -> switch opened {
      case Failure(problem): refuse(Problems.storage(problem));
      case Success(store): store.stat(object).then(found -> switch found {
          case Failure(problem): refuse(Problems.storage(problem));
          case Success(stat):
            final file:Outcome<BundleFile, CommandProblem> =
              Success({store: store, object: object, sizeBytes: stat.sizeBytes});
            Promise.resolve(file);
        });
    });
  }

  static function reference(name:String):StorageObjectRef {
    final finalName = StorageObjectNames.finalNameOfPartial(name);
    return finalName == null
      ? {providerId: PROVIDER, objectId: name, displayName: name, state: Final}
      : {providerId: PROVIDER, objectId: name, displayName: finalName, state: Partial};
  }

  static function refuse(problem:CommandProblem):Promise<Outcome<BundleFile, CommandProblem>> {
    final result:Outcome<BundleFile, CommandProblem> = Failure(problem);
    return Promise.resolve(result);
  }

  /** A new identifier for a bundle, an operation, or a receipt. */
  public static function newId(kind:String):String
    return '$kind-${Crypto.randomBytes(12).toString("hex")}';
}
