package expohx.test;

import expohx.document.DocumentTypes.DocumentCloseResult;
import expohx.document.DocumentTypes.DocumentOpenResult;
import expohx.document.DocumentTypes.DocumentReadResult;
import expohx.document.DocumentTypes.DocumentSelectionResult;
import expohx.document.DocumentTypes.DocumentSelectionRequest;
import expohx.document.DocumentTypes.DocumentShareResult;
import expohx.document.DocumentTypes.DocumentValidationFailure;
import expohx.document.ExpoDocumentCapabilities;
import expohx.document.ExpoDocumentHost;
import expohx.document.ExpoDocumentHost.ExpoDocumentReadHost;
import expohx.document.ExpoDocumentHost.NativeDocumentFileInfo;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerOptions;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerResult;
import expohx.document.ExpoDocumentHost.NativeResolvedShare;
import expohx.document.ExpoDocumentHost.NativeSharedPayload;
import js.lib.Promise;
import js.lib.Uint8Array;

class DocumentRuntimeMain {
  static function main():Void {
    AppStorageTest.run();
    final host = new FakeDocumentHost();
    final capability = new ExpoDocumentCapabilities(host);

    invalidRequest(capability, Math.NaN)
      .then(_ -> invalidRequest(capability, 1.5))
      .then(_ -> invalidRequest(capability, 9007199254740992.0))
      .then(_ -> {
        assert(host.selectionCalls == 0,
          "An invalid request reached the native picker.");
        select(capability, host, {
          canceled: true,
          assets: null
        }, result -> switch result {
          case Cancelled: true;
          default: false;
        });
      })
      .then(_ -> {
        final options = host.lastOptions;
        assert(options != null, "The native picker options were not retained.");
        assert(options.copyToCacheDirectory,
          "Selection did not request an app-cache copy.");
        assert(!options.multiple, "Selection unexpectedly allowed many files.");
        assert(!options.base64, "Selection unexpectedly requested base64 data.");
        assert(options.type.length == 1
          && options.type[0] == "application/octet-stream",
          "Selection changed the requested MIME policy.");
        select(capability, host, {
          canceled: true,
          assets: []
        }, invalid(InconsistentCancellation));
      })
      .then(_ -> select(capability, host, {
        canceled: false,
        assets: [{name: "backup.gpb", uri: "content://provider/backup", size: 4.0}]
      }, invalid(NotAppLocalFileUri)))
      .then(_ -> select(capability, host, {
        canceled: false,
        assets: [{name: "backup.gpb", uri: "file:///cache/backup.gpb", size: 2048.0}]
      }, invalid(SizeLimitExceeded(1024.0))))
      .then(_ -> {
        host.info = {exists: false, uri: "file:///cache/backup.gpb", size: 4.0};
        return select(capability, host, {
          canceled: false,
          assets: [{name: "backup.gpb", uri: "file:///cache/backup.gpb", size: 4.0}]
        }, invalid(MissingLocalCopy));
      })
      .then(_ -> {
        host.info = {exists: true, uri: "file:///cache/backup.gpb", size: 4.0};
        return select(capability, host, {
          canceled: false,
          assets: [{
            name: "backup.gpb",
            uri: "file:///cache/backup.gpb",
            size: 4.0,
            mimeType: "application/octet-stream"
          }]
        }, result -> switch result {
          case Selected(document):
            assert(document.name == "backup.gpb", "Selected name changed.");
            assert(document.sizeBytes == 4.0, "Observed size was not retained.");
            true;
          default: false;
        });
      })
      .then(_ -> {
        host.result = {
          canceled: false,
          assets: [{name: "backup.gpb", uri: "file:///cache/backup.gpb", size: 4.0, mimeType: "application/zip"}]
        };
        return capability.select(request()).then(result -> switch result {
          case Selected(document): capability.share(document).then(shared -> {
              assert(shared == Shared && host.sent == "file:///cache/backup.gpb application/zip",
                "The MIME type was not shared.");
              assert(capability.discard(document) && capability.discardAll()
                && host.removed.join(" ") == "file:///cache/backup.gpb all", "The picked copies were not deleted.");
              host.failRemoval = true;
              assert(!capability.discard(document) && !capability.discardAll(), "A failed removal was hidden.");
              host.failRemoval = false;
              assert(!capability.discard(AppStorageTest.finishedFile()) && host.removed.length == 2,
                "A file of the application was deleted as a picked copy.");
              true;
            });
          default: throw "Expected a selected document before sharing.";
        });
      })
      .then(_ -> {
        host.sharingAvailable = false;
        return capability.select(request()).then(result -> switch result {
          case Selected(document): capability.share(document).then(shared -> {
              assert(shared == SharingUnavailable, "Unavailable sharing was not preserved.");
              true;
            });
          default: throw "Expected a selected document before sharing.";
        });
      })
      .then(_ -> capability.select(request()).then(result -> switch result {
        case Selected(document): capability.openRead(document).then(opened -> switch opened {
            case Opened(reader):
              reader.read(2).then(first -> {
                assert(switch first {
                  case Read(chunk):
                    chunk.bytes.length == 2
                      && chunk.bytes.get(0) == 1
                      && !chunk.end;
                  case Failure(_): false;
                }, "The first bounded chunk was not preserved.");
                reader.read(2);
              }).then(second -> {
                assert(switch second {
                  case Read(chunk):
                    chunk.bytes.length == 2
                      && chunk.bytes.get(1) == 4
                      && chunk.end;
                  case Failure(_): false;
                }, "The final bounded chunk was not preserved.");
                reader.close();
              }).then(closed -> {
                assert(closed == Closed, "The native reader did not close.");
                true;
              });
            case NativeFailure(_): throw "Expected the local reader to open.";
          });
        default: throw "Expected a selected document before reading.";
      }))
      .then(_ -> {
        host.rejectSelection = true;
        return capability.select(request()).then(result -> {
          assert(switch result {
            case NativeFailure(SelectionFailed): true;
            default: false;
          }, "A rejected native copy did not become SelectionFailed.");
          true;
        });
      })
      .then(_ -> arrivals(new FakeDocumentHost()))
      .then(_ -> handOverAndSave(new FakeDocumentHost()))
      .then(_ -> {
        trace("Verified Expo document selection, bounded reading, sharing, arrival, and hand-over outcomes.");
      });
  }

  /** Each value here comes from another application. */
  static function arrivals(host:FakeDocumentHost):Promise<Bool> {
    final capability = new ExpoDocumentCapabilities(host);
    function expect(address:Null<String>, expected:String, ?maximumBytes:Float):Promise<Bool>
      return capability.arrival(address, maximumBytes == null ? 1024.0 : maximumBytes).then(result -> {
        final actual = switch result {
          case Nothing: "nothing";
          case Arrived(document): 'arrived ${document.name} ${document.sizeBytes}';
          case Refused(NotAFile): "not a file";
          case Refused(SeveralFiles): "several";
          case Refused(NotReadable): "not readable";
          case Refused(TooLarge(limit)): 'too large $limit';
        };
        assert(actual == expected, 'The address $address gave "$actual" and not "$expected".');
        true;
      });
    host.info = {exists: true, size: 4.0};
    return expect(null, "nothing")
      // An address of the application itself, of a web page, or of a test tool.
      .then(_ -> expect("gamecarry://", "nothing"))
      .then(_ -> expect("gamecarry://expo-sharing.example/x", "nothing"))
      .then(_ -> expect("https://example.com/world.gpb", "nothing"))
      .then(_ -> expect("content://files/a.gpb", "nothing", Math.NaN))
      .then(_ -> expect("file:///sdcard/Download/a.gpb", "not readable"))
      .then(_ -> {
        assert(host.copied.length == 0 && host.resolveCalls == 0, "An address without a file reached the host.");
        expect("content://com.android.externalstorage.documents/document/primary%3ADownload%2FMy%20world.gpb?x=1#y",
          "arrived My world.gpb 4");
      })
      .then(_ -> expect("content://media/external/file/1234", "arrived  4"))
      .then(_ -> expect("content://evil/..%2F..%2Ffiles%2Fx.gpb", "arrived x.gpb 4"))
      .then(_ -> expect("content://evil/a%00b%0A.mcworld", "arrived ab.mcworld 4"))
      .then(_ -> expect("content://evil/%E0%A4%A", "arrived  4"))
      .then(_ -> {
        assert(host.copied.length == 5, "A content address was not copied exactly one time.");
        assert(host.suffixes.join(",") == ".gpb,.bin,.gpb,.mcworld,.bin", "The cache lost a usable file extension.");
        host.info = {exists: true, size: 2048.0};
        expect("content://files/large.gpb", "too large 1024");
      })
      .then(_ -> {
        assert(host.removed.length == 1 && host.removed[0] == "file:///cache/arrived/6.gpb", "A copy that is too large was kept.");
        host.info = {exists: false, size: 4.0};
        expect("content://files/dead.gpb", "not readable");
      })
      .then(_ -> {
        host.info = {exists: true, size: -1.0};
        expect("content://files/dead.gpb", "not readable");
      })
      .then(_ -> {
        host.info = {exists: true, size: 4.0, uri: "file:///unrelated.gpb"};
        expect("content://files/mismatched.gpb", "not readable");
      })
      .then(_ -> {
        assert(host.removed.indexOf("file:///unrelated.gpb") < 0, "An unrelated address was deleted.");
        host.rejectCopy = true;
        expect("content://files/dead.gpb", "not readable");
      })
      // A share.
      .then(_ -> {
        host.info = {exists: true, size: 4.0};
        expect("gamecarry://expo-sharing", "not readable");
      })
      .then(_ -> {
        host.shared = [{value: "content://a/1", shareType: "file"}, {value: "content://a/2", shareType: "file"}];
        expect("gamecarry://expo-sharing/", "several");
      })
      .then(_ -> {
        host.shared = [{value: "https://example.com/world.mcworld", shareType: "url"}];
        expect("gamecarry://expo-sharing", "not a file");
      })
      .then(_ -> {
        host.shared = [{value: "https://example.com/world.mcworld", shareType: "file"}];
        expect("gamecarry://expo-sharing", "not a file");
      })
      .then(_ -> {
        host.shared = [{value: "content://a/photo", shareType: "image"}];
        expect("gamecarry://expo-sharing", "not a file");
      })
      .then(_ -> {
        assert(host.resolveCalls == 0, "Expo resolved a share that is no file. It uses the network for a link.");
        host.shared = [{value: "content://a/1", shareType: "file"}];
        host.resolved = [{contentUri: "file:/cache/expo-sharing/id/My world.mcworld", originalName: "My/../world.mcworld"}];
        expect("gamecarry://expo-sharing", "arrived My..world.mcworld 4");
      })
      .then(_ -> {
        assert(host.inspected == "file:///cache/expo-sharing/id/My world.mcworld", "The address of the copy is wrong.");
        host.resolved = [{contentUri: "https://example.com/x", originalName: "x"}];
        expect("gamecarry://expo-sharing", "not readable");
      })
      .then(_ -> {
        host.resolved = [{contentUri: null, originalName: null}];
        expect("gamecarry://expo-sharing", "not readable");
      })
      .then(_ -> {
        host.resolved = [];
        expect("gamecarry://expo-sharing", "not readable");
      })
      .then(_ -> {
        host.rejectResolve = true;
        expect("gamecarry://expo-sharing", "not readable");
      })
      .then(_ -> {
        host.throwShared = true;
        expect("gamecarry://expo-sharing", "not readable");
      });
  }

  static function handOverAndSave(host:FakeDocumentHost):Promise<Bool> {
    final capability = new ExpoDocumentCapabilities(host);
    return capability.select(request()).then(result -> switch result {
      case Selected(document):
        capability.handOver(document, "application/octet-stream").then(started -> {
          assert(started == HandedOver && host.handedOver == "file:///cache/backup.gpb application/octet-stream",
            "The hand-over did not get the file and its type.");
          host.rejectHandOver = true;
          capability.handOver(document, "application/octet-stream");
        }).then(refused -> {
          assert(refused == NotStarted, "A refused hand-over was reported as started.");
          capability.saveCopy(document);
        }).then(saved -> {
          assert(saved == Saved, "The copy was not reported.");
          host.folderSelected = false;
          capability.saveCopy(document);
        }).then(closed -> {
          assert(closed == NoFolderSelected, "A closed picker was reported as a copy.");
          host.rejectSave = true;
          capability.saveCopy(document);
        }).then(failed -> {
          assert(switch failed {
            case NativeFailure(SaveFailed): true;
            default: false;
          }, "A failed copy was not reported.");
          true;
        });
      default: throw "Expected a selected document before the hand-over.";
    });
  }

  static function select(
    capability:ExpoDocumentCapabilities,
    host:FakeDocumentHost,
    result:NativeDocumentPickerResult,
    expected:DocumentSelectionResult->Bool
  ):Promise<Bool> {
    host.result = result;
    host.rejectSelection = false;
    return capability.select(request()).then(actual -> {
      assert(expected(actual), 'Unexpected selection result: $actual');
      true;
    });
  }

  static function invalid(
    expected:DocumentValidationFailure
  ):DocumentSelectionResult->Bool
    return result -> switch result {
      case Invalid(actual): sameValidationFailure(actual, expected);
      default: false;
    };

  static function sameValidationFailure(
    actual:DocumentValidationFailure,
    expected:DocumentValidationFailure
  ):Bool return switch [actual, expected] {
    case [InvalidMaximumSize, InvalidMaximumSize]
      | [EmptyMimeTypes, EmptyMimeTypes]
      | [InconsistentCancellation, InconsistentCancellation]
      | [WrongSelectionCount, WrongSelectionCount]
      | [EmptyName, EmptyName]
      | [EmptyUri, EmptyUri]
      | [NotAppLocalFileUri, NotAppLocalFileUri]
      | [MissingLocalCopy, MissingLocalCopy]
      | [MissingSize, MissingSize]
      | [InvalidSize, InvalidSize]: true;
    case [SizeLimitExceeded(actualLimit), SizeLimitExceeded(expectedLimit)]:
      actualLimit == expectedLimit;
    case [SizeChanged(actualSelected, actualObserved),
      SizeChanged(expectedSelected, expectedObserved)]:
      actualSelected == expectedSelected && actualObserved == expectedObserved;
    default: false;
  };

  static function request():DocumentSelectionRequest return {
    mimeTypes: ["application/octet-stream"],
    maximumBytes: 1024.0
  };

  static function invalidRequest(
    capability:ExpoDocumentCapabilities,
    maximumBytes:Float
  ):Promise<Bool> return capability.select({
    mimeTypes: ["application/octet-stream"],
    maximumBytes: maximumBytes
  }).then(result -> {
    assert(switch result {
      case Invalid(InvalidMaximumSize): true;
      default: false;
    }, "An invalid maximum size was accepted.");
    true;
  });

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}

private final class FakeDocumentHost implements ExpoDocumentHost {
  public var result:NativeDocumentPickerResult = {
    canceled: false,
    assets: [{name: "backup.gpb", uri: "file:///cache/backup.gpb", size: 4.0}]
  };
  public var info:NativeDocumentFileInfo = {
    exists: true,
    uri: "file:///cache/backup.gpb",
    size: 4.0
  };
  public var sharingAvailable = true;
  public var rejectSelection = false;
  public var selectionCalls = 0;
  public var lastOptions:Null<NativeDocumentPickerOptions> = null;

  public function new() {}

  public function select(
    options:NativeDocumentPickerOptions
  ):Promise<NativeDocumentPickerResult> {
    selectionCalls++;
    lastOptions = options;
    return rejectSelection ? Promise.reject("copy failed") : Promise.resolve(result);
  }

  public function inspect(uri:String):NativeDocumentFileInfo {
    inspected = uri;
    return info;
  }

  public function openRead(_uri:String):Promise<ExpoDocumentReadHost> {
    final source = new FakeDocumentReadHost(
      new Uint8Array([1, 2, 3, 4])
    );
    final reader:ExpoDocumentReadHost = {
      read: source.read,
      close: source.close
    };
    return Promise.resolve(reader);
  }

  public function isSharingAvailable():Promise<Bool>
    return Promise.resolve(sharingAvailable);

  public var sent = "";
  public var removed:Array<String> = [];
  public var failRemoval = false;

  public function share(uri:String, mimeType:Null<String>):Promise<Void> {
    sent = '$uri $mimeType';
    return Promise.resolve(null);
  }

  public function remove(uri:String):Void {
    if (failRemoval)
      throw "A native error.";
    removed.push(uri);
  }

  public function removePickedCopies():Void
    remove("all");

  public var shared:Array<NativeSharedPayload> = [];
  public var resolved:Array<NativeResolvedShare> = [];
  public var throwShared = false;
  public var rejectResolve = false;
  public var rejectCopy = false;
  public var rejectHandOver = false;
  public var rejectSave = false;
  public var folderSelected = true;
  public var resolveCalls = 0;
  public var inspected = "";
  public var handedOver = "";
  public final copied:Array<String> = [];
  public final suffixes:Array<String> = [];

  public function sharedPayloads():Array<NativeSharedPayload> {
    if (throwShared)
      throw "native";
    return shared;
  }

  public function resolveShared():Promise<Array<NativeResolvedShare>> {
    resolveCalls++;
    return rejectResolve ? Promise.reject("network") : Promise.resolve(resolved);
  }

  public function copyIn(contentUri:String, suffix:String):Promise<String> {
    if (rejectCopy)
      return Promise.reject("dead address");
    copied.push(contentUri);
    suffixes.push(suffix);
    return Promise.resolve('file:///cache/arrived/${copied.length}$suffix');
  }

  public function forgetCopies():Void {}

  public function handOver(uri:String, mimeType:String):Promise<Void> {
    handedOver = '$uri $mimeType';
    return rejectHandOver ? Promise.reject("no activity") : Promise.resolve(null);
  }

  public function saveCopy(_uri:String):Promise<Bool>
    return rejectSave ? Promise.reject("full") : Promise.resolve(folderSelected);
}

private final class FakeDocumentReadHost {
  final bytes:Uint8Array;
  var offset = 0;

  public function new(bytes:Uint8Array)
    this.bytes = bytes;

  public function read(maximumBytes:Int):Promise<Uint8Array> {
    final end = Std.int(Math.min(offset + maximumBytes, bytes.length));
    final chunk = bytes.slice(offset, end);
    offset = end;
    return Promise.resolve(chunk);
  }

  public function close():Promise<Void>
    return Promise.resolve(null);
}
