package expohx.test;

import expohx.ExpoRoot;
import expohx.document.AppStorage;
import expohx.document.DocumentTypes.DocumentSelectionResult;
import expohx.document.ExpoDocuments.official;
import expohx.document.OfficialAppStorageHost;
import genes.react.Element;
import haxe.io.Bytes;

class BuildMain {
  static function main():Void {
    ExpoRoot.register(Root);
    final storage = new AppStorage(new OfficialAppStorageHost());
    switch storage.folder("files") {
      case Done(folder):
        folder.discardUnfinished();
        folder.list();
        folder.remove("old.bin");
        switch folder.create("proof.bin") {
          case Done(file):
            file.append(Bytes.alloc(1));
            switch file.openRead() {
              case Done(reader):
                reader.close();
                file.finish();
              case Failed(_): file.discard();
            }
          case Failed(_):
        }
        switch folder.openRead("proof.bin") {
          case Done(file):
            file.read(0, 1);
            file.close();
          case Failed(_):
        }
      case Failed(_):
    }
    final documents = official();
    documents.discardAll();
    documents.select({
      mimeTypes: ["application/octet-stream"],
      maximumBytes: 1048576.0
    }).then(result -> switch result {
      case Selected(document):
        switch storage.openRead(document) {
          case Done(reader): reader.close();
          case Failed(_):
        }
        documents.share(document);
        documents.discard(document);
        documents.handOver(document, "application/octet-stream");
        documents.saveCopy(document);
        documents.openRead(document);
      case Cancelled | Invalid(_) | NativeFailure(_): null;
    });
    documents.forgetArrivals();
    documents.arrival("content://proof/file.bin", 1048576.0);
  }
}

@:genes.reactComponent
function Root():Element {
  throw "The Expo binding proof does not render this component";
}
