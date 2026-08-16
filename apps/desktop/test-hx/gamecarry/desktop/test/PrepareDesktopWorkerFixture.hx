package gamecarry.desktop.test;

import gamecarry.bundle.node.test.NodeBundleWriterTest;
import gamecarry.storage.node.LocalFilesystemStore;
import js.Node;
import js.lib.Promise;
import tink.core.Outcome;

private typedef PreparedDesktopWorkerFixture = {
  final validObjectId:String;
  final largeObjectId:String;
}

/** Creates real writer-owned archives for the Electron utility-process smoke. */
class PrepareDesktopWorkerFixture {
  static inline final MARKER = "GAMECARRY_DESKTOP_FIXTURE ";

  static function main():Void {
    final root = Node.process.argv[2];
    if (root == null || root.length == 0)
      fail("The desktop fixture root is missing.");
    LocalFilesystemStore.open("desktop-local", root).then(opened -> switch opened {
      case Failure(_): Promise.reject("The desktop fixture root could not be opened.");
      case Success(store):
        NodeBundleWriterTest.createValidCandidate(store,
          "desktop-worker-valid.gpb").then(valid ->
          NodeBundleWriterTest.createSyntheticCandidate(store,
            "desktop-worker-large.gpb").then(large -> {
              final result:PreparedDesktopWorkerFixture = {
                validObjectId: valid.objectId,
                largeObjectId: large.objectId
              };
              Sys.println('$MARKER${haxe.Json.stringify(result)}');
              true;
            })
        );
    });
  }

  static function fail<T>(message:String):T
    throw message;
}
