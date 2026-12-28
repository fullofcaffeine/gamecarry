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
      .then(_ -> {
        trace("Verified Expo document selection, bounded reading, and sharing outcomes.");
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

  public function inspect(_uri:String):NativeDocumentFileInfo
    return info;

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

  public function share(_uri:String):Promise<Void>
    return Promise.resolve(null);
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
