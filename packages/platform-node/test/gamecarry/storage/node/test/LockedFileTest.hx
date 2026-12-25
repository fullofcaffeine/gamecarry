package gamecarry.storage.node.test;

import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Promise;
import js.node.Fs;
import js.node.Path;
import tink.core.Outcome;

/** A stored backup that another program holds is `busy`, not missing or invalid. */
class LockedFileTest {
  public static function run(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    if (!ExclusiveFileLock.available()) {
      trace("Not run on this system: a stored file that another program locks (Windows only).");
      return Promise.resolve(Done);
    }
    final name = "locked-by-another-program.gpb";
    final path = Path.join(root, name);
    Fs.writeFileSync(path, "locked");
    final object:StorageObjectRef = {
      providerId: "local-conformance",
      objectId: name,
      displayName: name,
      state: Final
    };
    return ExclusiveFileLock.during(path, () -> expectBusy("read", store.read(object))
      .then(_ -> expectBusy("delete", store.deleteFinal(object)))).then(_ -> {
        if (Fs.readFileSync(path).toString() != "locked")
          throw "a refused delete must leave the file intact";
        Fs.unlinkSync(path);
        return Done;
      });
  }

  static function expectBusy<T>(label:String, promise:StoragePromise<T>):Promise<StorageAck>
    return promise.then(result -> switch result {
      case Success(_): throw '$label of a locked file succeeded';
      case Failure(problem):
        if (problem.code != StorageErrorCode.Busy)
          throw '$label of a locked file gave ${problem.code}';
        Done;
    });
}
