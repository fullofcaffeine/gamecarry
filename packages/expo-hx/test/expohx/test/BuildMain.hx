package expohx.test;

import expohx.ExpoRoot;
import expohx.document.AppStorage;
import expohx.document.DocumentTypes.DocumentSelectionResult;
import expohx.document.ExpoDocuments.official;
import expohx.document.OfficialAppStorageHost;
import genes.react.Element;

class BuildMain {
  static function main():Void {
    ExpoRoot.register(Root);
    final storage = new AppStorage(new OfficialAppStorageHost());
    switch storage.folder("files") {
      case Done(folder):
        folder.discardUnfinished();
        switch folder.create("proof.bin") {
          case Done(file): file.finish();
          case Failed(_): null;
        }
      case Failed(_):
    }
    final documents = official();
    documents.select({
      mimeTypes: ["application/octet-stream"],
      maximumBytes: 1048576.0
    }).then(result -> switch result {
      case Selected(document): documents.openRead(document);
      case Cancelled | Invalid(_) | NativeFailure(_): null;
    });
  }
}

@:genes.reactComponent
function Root():Element {
  throw "The Expo binding proof does not render this component";
}
