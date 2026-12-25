package gamecarry.source.node;

import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadOpenResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReadResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReader;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import gamecarry.engine.bundle.RawBundlePlanner.BundlePayloadLocation;
import gamecarry.storage.node.HostIdentity;
import gamecarry.storage.node.NodeJsError;
import haxe.ds.ReadOnlyArray;
import js.lib.Object;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/** Closed, redacted reasons why a selected folder could not be read. */
@:ts.type("'requestInvalid' | 'rootMissing' | 'rootIsLink' | 'rootNotDirectory' | 'linkEntry' | 'specialEntry' | 'hardLinkedFile' | 'otherDisk' | 'identityUnavailable' | 'nameNotUnicode' | 'nameNotNfc' | 'nameNotPortable' | 'unreadable' | 'inUse' | 'changedDuringRead' | 'limitExceeded' | 'pathNotObserved' | 'cancelled' | 'hostFailed'")
enum abstract SelectedFolderProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final RootMissing = "rootMissing";
  final RootIsLink = "rootIsLink";
  final RootNotDirectory = "rootNotDirectory";
  final LinkEntry = "linkEntry";
  final SpecialEntry = "specialEntry";
  final HardLinkedFile = "hardLinkedFile";
  final OtherDisk = "otherDisk";
  final IdentityUnavailable = "identityUnavailable";
  final NameNotUnicode = "nameNotUnicode";
  final NameNotNfc = "nameNotNfc";
  final NameNotPortable = "nameNotPortable";
  final Unreadable = "unreadable";
  final InUse = "inUse";
  final ChangedDuringRead = "changedDuringRead";
  final LimitExceeded = "limitExceeded";
  final PathNotObserved = "pathNotObserved";
  final Cancelled = "cancelled";
  final HostFailed = "hostFailed";

  public inline function value():String
    return this;
}

/** Names the explicit limit that stopped a read. */
@:ts.type("'entries' | 'depth' | 'pathBytes' | 'fileBytes' | 'totalBytes' | 'metadataTextTotal'")
enum abstract SelectedFolderLimitKind(String) {
  final Entries = "entries";
  final Depth = "depth";
  final PathBytes = "pathBytes";
  final FileBytes = "fileBytes";
  final TotalBytes = "totalBytes";
  final MetadataTextTotal = "metadataTextTotal";
}

/**
 * One typed refusal.
 *
 * `path` is a canonical path relative to the selected folder, or `null` when
 * the problem concerns the selected folder itself. A native host path and a
 * native error message never enter this value, so it is safe to show or store.
 * For a refused name, `path` names the containing directory because the name
 * itself may not be printable.
 */
class SelectedFolderProblem {
  public final kind:SelectedFolderProblemKind;
  public final code:String;
  public final message:String;
  public final path:Null<String>;
  public final limit:Null<SelectedFolderLimitKind>;

  public function new(kind:SelectedFolderProblemKind, ?path:String, ?limit:SelectedFolderLimitKind) {
    this.kind = kind;
    this.code = 'source.selected-folder.${kind.value()}';
    this.path = path == null || path == "" ? null : path;
    this.limit = limit == null ? null : limit;
    this.message = switch kind {
      case RequestInvalid: "The folder read request is invalid.";
      case RootMissing: "The selected folder does not exist.";
      case RootIsLink: "The selected folder is a link. Select the real folder instead.";
      case RootNotDirectory: "The selected path is not a folder.";
      case LinkEntry: "The selected folder contains a link. GameCarry does not follow links.";
      case SpecialEntry: "The selected folder contains an entry that is not a plain file or folder.";
      case HardLinkedFile: "The selected folder contains a file that has more than one name on this disk.";
      case OtherDisk: "The selected folder contains a folder that belongs to another disk.";
      case IdentityUnavailable: "This disk does not identify its files, so GameCarry cannot read the folder safely.";
      case NameNotUnicode: "The selected folder contains a name that is not valid Unicode.";
      case NameNotNfc: "The selected folder contains a name that is not in canonical Unicode form (NFC).";
      case NameNotPortable: "The selected folder contains a name that cannot be stored portably.";
      case Unreadable: "The operating system did not allow GameCarry to read part of the selected folder.";
      case InUse:
        "Another program is using a file in the selected folder. Close Minecraft, wait for it to finish saving, and try again.";
      case ChangedDuringRead:
        "The selected folder changed while GameCarry was reading it. Close Minecraft, wait for it to finish saving, and try again.";
      case LimitExceeded: "The selected folder is larger than an explicit read limit.";
      case PathNotObserved: "The requested path is not a file in this folder observation.";
      case Cancelled: "The folder read was cancelled.";
      case HostFailed: "The operating system reported an unexpected error while reading the selected folder.";
    };
  }
}

/**
 * Explicit resource limits for one read.
 *
 * Byte limits are unsigned decimal text because a JavaScript number cannot
 * represent every size above 2^53 exactly.
 */
typedef SelectedFolderLimits = {
  /** Files plus directories below the selected folder. At most 100000. */
  final maxEntries:Int;

  /** Path segments below the selected folder. At most 64. */
  final maxDepth:Int;

  final maxFileBytes:String;
  final maxTotalBytes:String;

  /** Largest `.json` file whose text is returned. At most 1 MiB. */
  final maxMetadataTextBytes:Int;

  /** All returned text together. At most 64 MiB. */
  final maxTotalMetadataTextBytes:Int;
}

/** Says why `contentUtf8` is or is not present. A missing text is never silent. */
@:ts.type("'notMetadata' | 'captured' | 'tooLarge' | 'notUtf8'")
enum abstract SelectedFolderTextState(String) {
  final NotMetadata = "notMetadata";
  final Captured = "captured";
  final TooLarge = "tooLarge";
  final NotUtf8 = "notUtf8";
}

/**
 * One verified file observation.
 *
 * `path`, `sizeBytes`, and `contentUtf8` have the same meaning as the Bedrock
 * inventory input. The path is relative to the selected folder, so a caller
 * adds its own logical prefix such as `minecraftWorlds/NAME/`.
 */
@:ts.type("Readonly<{ path: string; sizeBytes: string; sha256: string; contentUtf8: string | null; textState: 'notMetadata' | 'captured' | 'tooLarge' | 'notUtf8' }>")
typedef SelectedFolderFile = {
  final path:String;
  final sizeBytes:String;
  final sha256:String;
  final contentUtf8:Null<String>;
  final textState:SelectedFolderTextState;
}

/** Complete, ordered facts about one folder. It contains no native host path. */
@:ts.type("Readonly<{ files: readonly SelectedFolderFile[]; directories: readonly string[]; totalBytes: string }>")
typedef SelectedFolderObservation = {
  @:ts.type("readonly SelectedFolderFile[]") final files:ReadOnlyArray<SelectedFolderFile>;

  /** Every directory below the selected folder, including empty ones. */
  @:ts.type("readonly string[]") final directories:ReadOnlyArray<String>;

  final totalBytes:String;
}

/** Fixed points where a test can change the folder between two reader steps. */
@:ts.type("'directoryListed' | 'entryObserved' | 'fileOpened' | 'fileHashed' | 'beforeFinalCheck'")
enum abstract SelectedFolderReadStep(String) {
  final DirectoryListed = "directoryListed";
  final EntryObserved = "entryObserved";
  final FileOpened = "fileOpened";
  final FileHashed = "fileHashed";
  final BeforeFinalCheck = "beforeFinalCheck";
}

/**
 * Test seam, accepted only by `SelectedFolderReader.readObserved`. The reader
 * calls it with a step and a relative path. It cannot change the result
 * directly; it only gives a test a deterministic moment to change the folder
 * on disk. A seam that throws ends the read as `hostFailed`.
 */
typedef SelectedFolderReadSeam = {
  final onStep:(step:SelectedFolderReadStep, path:String) -> Void;
}

typedef SelectedFolderReadRequest = {
  /** Absolute path of the one folder the user explicitly selected. */
  final selectedFolder:String;

  final limits:SelectedFolderLimits;
  final cancellation:BundleWriteCancellation;
}

typedef SelectedFolderReadResult = Outcome<SelectedFolderSnapshot, SelectedFolderProblem>;
typedef SelectedFolderSourceResult = Outcome<BundlePayloadSource, SelectedFolderProblem>;
typedef SelectedFolderSourcesResult = Outcome<Array<BundlePayloadSource>, SelectedFolderProblem>;

enum SelectedFolderNameResult {
  NameAccepted(name:String);
  NameRefused(kind:SelectedFolderProblemKind);
}

@:ts.type("bigint")
private extern class FolderBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class FolderStats {
  final dev:FolderBigInt;
  final ino:FolderBigInt;
  final nlink:FolderBigInt;
  final size:FolderBigInt;
  final mtimeNs:FolderBigInt;
  final ctimeNs:FolderBigInt;
  function isFile():Bool;
  function isDirectory():Bool;
  function isSymbolicLink():Bool;
}

private typedef FolderFsConstants = {
  final O_RDONLY:Int;
  final ?O_NOFOLLOW:Int;
  final ?O_NONBLOCK:Int;
}

/** Read-only Node calls. This extern deliberately declares no writing call. */
@:jsRequire("node:fs")
private extern class FolderFs {
  static final constants:FolderFsConstants;
  static function lstat(path:String, options:{bigint:Bool}, callback:Null<NodeJsError>->FolderStats->Void):Void;
  static function fstat(descriptor:Int, options:{bigint:Bool}, callback:Null<NodeJsError>->FolderStats->Void):Void;
  static function readdir(path:String, encoding:FolderNameEncoding, callback:Null<NodeJsError>->Array<Buffer>->Void):Void;
  static function open(path:String, flags:Int, callback:Null<NodeJsError>->Int->Void):Void;
  static function read(descriptor:Int, buffer:Buffer, offset:Int, length:Int, position:Null<Int>,
    callback:Null<NodeJsError>->Int->Buffer->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
}

/** Raw names are requested as bytes so an invalid name cannot be silently repaired. */
@:ts.type("'buffer'")
private enum abstract FolderNameEncoding(String) {
  final RawBytes = "buffer";
}

@:jsRequire("node:path")
private extern class FolderPath {
  static final sep:String;
  static function isAbsolute(path:String):Bool;
  static function resolve(path:String):String;
  static function join(parts:haxe.extern.Rest<String>):String;
}

@:jsRequire("node:buffer")
private extern class FolderBuffer {
  static function isUtf8(input:Buffer):Bool;
}

@:ts.type("import('node:crypto').Hash")
private extern class FolderHash {
  function update(data:Buffer):FolderHash;
  function digest(encoding:String):String;
}

@:jsRequire("node:crypto")
private extern class FolderCrypto {
  static function createHash(algorithm:String):FolderHash;
}

/** Exact JavaScript Unicode normalization used at the untrusted name boundary. */
@:native("String.prototype.normalize")
private extern class FolderUnicodeNormalization {
  public static function call(value:String, form:String):String;
}

/** The facts that must stay equal for an entry to count as unchanged. */
private typedef FolderIdentity = {
  final dev:String;
  final ino:String;
  final size:String;
  final mtimeNs:String;
  final ctimeNs:String;
}

private typedef ObservedDirectory = {
  final path:String;
  final segments:Array<String>;
  final identity:FolderIdentity;
  final listing:String;
}

private typedef ObservedFile = {
  final segments:Array<String>;
  final identity:FolderIdentity;
  final file:SelectedFolderFile;
}

/**
 * Reads one user-selected folder into verified observations.
 *
 * Why: the first backup command needs exact facts about one world folder
 * before any planner or archive writer runs.
 *
 * What: the result lists every file with a canonical relative path, exact
 * size, and SHA-256 digest, plus UTF-8 text for small `.json` files. Every
 * entry is either in the result or the cause of one typed refusal.
 *
 * How: the reader never follows a link and never writes. It observes each
 * entry with `lstat`, opens files with `O_NOFOLLOW` where Node has it, compares
 * the opened handle with the observation, hashes bounded chunks, and compares
 * again. A final pass repeats every listing and observation. Any difference is
 * `changedDuringRead`, never a partial result.
 *
 * This is the narrow owner-only exception in ADR 0012. It is not the plugin
 * containment boundary and does not satisfy a containment profile.
 */
@:allow(gamecarry.source.node.FolderWalk)
@:allow(gamecarry.source.node.SelectedFolderSnapshot)
@:allow(gamecarry.source.node.FolderPayloadOpening)
@:allow(gamecarry.source.node.FolderPayloadReader)
class SelectedFolderReader {
  public static inline final MAX_ENTRIES = 100000;
  public static inline final MAX_DEPTH = 64;
  public static inline final MAX_METADATA_TEXT_BYTES = 1048576;
  public static inline final MAX_TOTAL_METADATA_TEXT_BYTES = 67108864;
  public static inline final MAX_NAME_BYTES = 255;

  /**
   * Longest path below the selected folder, in UTF-8 bytes.
   *
   * The Bedrock inventory refuses a whole logical path above 1024 UTF-8 bytes.
   * A caller puts `minecraftWorlds/NAME/` in front of every path, which is at
   * most 16 + 255 + 1 = 272 bytes. 1024 - 272 leaves 752.
   */
  public static inline final MAX_RELATIVE_PATH_BYTES = 752;
  static inline final CHUNK_BYTES = 1048576;

  static final DECIMAL = ~/^(0|[1-9][0-9]{0,38})$/;
  static final WINDOWS_RESERVED_NAME = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;

  /** Limits for one Bedrock world: 4 GiB per file and 64 GiB in total. */
  public static function defaultLimits():SelectedFolderLimits
    return {
      maxEntries: MAX_ENTRIES,
      maxDepth: 32,
      maxFileBytes: "4294967296",
      maxTotalBytes: "68719476736",
      maxMetadataTextBytes: MAX_METADATA_TEXT_BYTES,
      maxTotalMetadataTextBytes: MAX_TOTAL_METADATA_TEXT_BYTES
    };

  public static function read(request:SelectedFolderReadRequest):Future<SelectedFolderReadResult>
    return readObserved(request, null);

  /** The same read with a test seam. Only this package's tests may call it. */
  @:allow(gamecarry.source.node.test)
  static function readObserved(request:SelectedFolderReadRequest,
      seam:Null<SelectedFolderReadSeam>):Future<SelectedFolderReadResult> {
    final trigger = new FutureTrigger<SelectedFolderReadResult>();
    final limits = request.limits;
    final selected = request.selectedFolder;
    if (selected == "" || selected.indexOf("\x00") >= 0 || !FolderPath.isAbsolute(selected) || !validLimits(limits)) {
      trigger.trigger(Failure(new SelectedFolderProblem(RequestInvalid)));
      return trigger.asFuture();
    }
    final owned:SelectedFolderLimits = {
      maxEntries: limits.maxEntries,
      maxDepth: limits.maxDepth,
      maxFileBytes: limits.maxFileBytes,
      maxTotalBytes: limits.maxTotalBytes,
      maxMetadataTextBytes: limits.maxMetadataTextBytes,
      maxTotalMetadataTextBytes: limits.maxTotalMetadataTextBytes
    };
    // `resolve` removes a trailing separator. With one, `lstat` would follow a
    // link in the last position and report the directory behind it.
    new FolderWalk(FolderPath.resolve(selected), owned, request.cancellation, seam, trigger).start();
    return trigger.asFuture();
  }

  /**
   * Decides whether one raw directory entry name can become a path segment.
   *
   * These rules were copied by hand from the segment rules of the Bedrock
   * inventory's `validateEntry`. No test compares the two rule sets, because
   * this package does not depend on the Minecraft package. Change both
   * together.
   */
  public static function checkName(raw:Buffer):SelectedFolderNameResult {
    if (!FolderBuffer.isUtf8(raw))
      return NameRefused(NameNotUnicode);
    final name = raw.toString("utf8");
    if (FolderUnicodeNormalization.call(name, "NFC") != name)
      return NameRefused(NameNotNfc);
    if (raw.length == 0 || raw.length > MAX_NAME_BYTES || name == "." || name == ".."
      || WINDOWS_RESERVED_NAME.match(name) || StringTools.endsWith(name, ".") || StringTools.endsWith(name, " "))
      return NameRefused(NameNotPortable);
    for (index in 0...name.length) {
      final code = name.charCodeAt(index);
      if (code == null || code < 0x20 || code == 0x7f || '\\/<>:"|?*'.indexOf(name.charAt(index)) >= 0)
        return NameRefused(NameNotPortable);
    }
    return NameAccepted(name);
  }

  static function validLimits(limits:SelectedFolderLimits):Bool
    return limits.maxEntries >= 1 && limits.maxEntries <= MAX_ENTRIES && limits.maxDepth >= 1
      && limits.maxDepth <= MAX_DEPTH && DECIMAL.match(limits.maxFileBytes) && DECIMAL.match(limits.maxTotalBytes)
      && limits.maxMetadataTextBytes >= 0 && limits.maxMetadataTextBytes <= MAX_METADATA_TEXT_BYTES
      && limits.maxTotalMetadataTextBytes >= 0 && limits.maxTotalMetadataTextBytes <= MAX_TOTAL_METADATA_TEXT_BYTES;

  static function absolute(root:String, segments:Array<String>):String
    return segments.length == 0 ? root : FolderPath.join(root, segments.join(FolderPath.sep));

  /** Never follows a link where Node can ask for that, and never blocks on a FIFO. */
  static function openFlags():Int {
    final constants = FolderFs.constants;
    final noFollow = constants.O_NOFOLLOW;
    final nonBlocking = constants.O_NONBLOCK;
    return constants.O_RDONLY | (noFollow == null ? 0 : noFollow) | (nonBlocking == null ? 0 : nonBlocking);
  }

  /** Without `O_NOFOLLOW`, only a usable file number can show a replaced entry. */
  static function provable(stats:FolderStats):Bool
    return FolderFs.constants.O_NOFOLLOW != null
      || HostIdentity.usable(stats.dev.toString(), stats.ino.toString());

  static function identityOf(stats:FolderStats):FolderIdentity
    return {
      dev: stats.dev.toString(),
      ino: stats.ino.toString(),
      size: stats.size.toString(),
      mtimeNs: stats.mtimeNs.toString(),
      ctimeNs: stats.ctimeNs.toString()
    };

  static function sameIdentity(left:FolderIdentity, right:FolderIdentity):Bool
    return left.dev == right.dev && left.ino == right.ino && left.size == right.size
      && left.mtimeNs == right.mtimeNs && left.ctimeNs == right.ctimeNs;

  /** Sorted, joined names. A valid name never contains the `/` separator. */
  static function listingOf(rawNames:Array<Buffer>):String {
    final names = [for (raw in rawNames) raw.toString("hex")];
    names.sort(compareStrings);
    return names.join("/");
  }

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length ? compareStrings(left, right) : (left.length < right.length ? -1 : 1);

  /** Adds two unsigned decimal texts without passing through a float. */
  static function addDecimal(left:String, right:String):String {
    var result = "";
    var carry = 0;
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
      var sum = carry;
      if (leftIndex >= 0)
        sum += digitAt(left, leftIndex--);
      if (rightIndex >= 0)
        sum += digitAt(right, rightIndex--);
      result = Std.string(sum % 10) + result;
      carry = Std.int(sum / 10);
    }
    return result;
  }

  /**
   * Asks the caller's cancellation token. A token that throws must not escape
   * from a filesystem callback, so it becomes a typed source failure.
   */
  static function streamStop(cancellation:BundleWriteCancellation):Null<BundleWriteProblem> {
    try {
      return cancellation.isRequested() ? new BundleWriteProblem(BundleWriteProblemKind.Cancelled) : null;
    } catch (_:haxe.Exception) {
      return new BundleWriteProblem(BundleWriteProblemKind.SourceFailed);
    }
  }

  static function digitAt(value:String, index:Int):Int
    return "0123456789".indexOf(value.charAt(index));

  /**
   * Reads Node's optional error code as a nullable string, never `undefined`.
   * This is the same narrow expression that `NodeStorageErrors` uses.
   */
  static function codeOf(error:NodeJsError):Null<String>
    return js.Syntax.code("{0}.code ?? null", error);

  /** Subtracts a smaller or equal unsigned decimal text. */
  static function subtractDecimal(left:String, right:String):String {
    var result = "";
    var borrow = 0;
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    while (leftIndex >= 0) {
      var digit = digitAt(left, leftIndex--) - borrow;
      if (rightIndex >= 0)
        digit -= digitAt(right, rightIndex--);
      borrow = digit < 0 ? 1 : 0;
      result = Std.string(digit < 0 ? digit + 10 : digit) + result;
    }
    var start = 0;
    while (start < result.length - 1 && result.charAt(start) == "0")
      start++;
    return result.substr(start);
  }
}

private typedef ObservedParent = {
  final segments:Array<String>;
  final identity:FolderIdentity;
}

/**
 * A finished observation plus a way to read the same files again.
 *
 * The selected folder's host path and the file identities live only inside a
 * function closure. Serializing this object, for example with
 * `JSON.stringify`, therefore cannot expose them.
 */
class SelectedFolderSnapshot {
  final frozen:SelectedFolderObservation;
  final sourceFor:(path:String, archivePath:String, cancellation:BundleWriteCancellation) -> SelectedFolderSourceResult;

  @:allow(gamecarry.source.node.FolderWalk)
  private function new(root:String, observation:SelectedFolderObservation, observedFiles:Array<ObservedFile>,
      observedDirectories:Array<ObservedDirectory>) {
    this.frozen = observation;
    final files:Map<String, ObservedFile> = [];
    final directories:Map<String, FolderIdentity> = [];
    for (entry in observedFiles)
      files[entry.file.path] = entry;
    for (entry in observedDirectories)
      directories[entry.path] = entry.identity;
    this.sourceFor = (path, archivePath, cancellation) -> {
      final observed = files[path];
      if (observed == null)
        return Failure(new SelectedFolderProblem(PathNotObserved));
      final parents:Array<ObservedParent> = [];
      for (depth in 0...observed.segments.length) {
        final segments = observed.segments.slice(0, depth);
        final identity = directories[segments.join("/")];
        if (identity == null)
          return Failure(new SelectedFolderProblem(PathNotObserved));
        parents.push({segments: segments, identity: identity});
      }
      final source:BundlePayloadSource = new FolderPayloadSource(archivePath,
        () -> new FolderPayloadOpening(root, observed, parents, cancellation).start());
      return Success(source);
    };
  }

  public function observation():SelectedFolderObservation
    return frozen;

  /**
   * Returns a source that streams one observed file again.
   *
   * `path` must be exactly one `files[].path` of this observation. Anything
   * else, including a parent-relative or absolute path, is `pathNotObserved`.
   * The source fails with `sourceChanged` when the folder, the file, or one of
   * its parent directories no longer matches the observation.
   *
   * The match is by file identity, size, and times. It does not hash the
   * bytes again. The bundle writer compares the SHA-256 of the streamed bytes
   * with the planned digest, and that comparison is the byte proof.
   */
  public function payloadSource(path:String, archivePath:String,
      cancellation:BundleWriteCancellation):SelectedFolderSourceResult
    return sourceFor(path, archivePath, cancellation);

  /** Binds every payload of one plan, or reports the first path that was not observed. */
  public function payloadSources(payloads:ReadOnlyArray<BundlePayloadLocation>,
      cancellation:BundleWriteCancellation):SelectedFolderSourcesResult {
    final sources:Array<BundlePayloadSource> = [];
    for (payload in payloads)
      switch sourceFor(payload.sourcePath, payload.archivePath, cancellation) {
        case Success(source): sources.push(source);
        case Failure(problem): return Failure(problem);
      }
    return Success(sources);
  }
}

/** Holds only the archive path and a function, so it serializes without a host path. */
private class FolderPayloadSource implements BundlePayloadSource {
  public final archivePath:String;

  final opener:Void->Future<BundlePayloadOpenResult>;

  public function new(archivePath:String, opener:Void->Future<BundlePayloadOpenResult>) {
    this.archivePath = archivePath;
    this.opener = opener;
  }

  public function open():Future<BundlePayloadOpenResult>
    return opener();
}

/** One attempt to open an observed file again. */
private class FolderPayloadOpening {
  final root:String;
  final observed:ObservedFile;
  final parents:Array<ObservedParent>;
  final cancellation:BundleWriteCancellation;

  public function new(root:String, observed:ObservedFile, parents:Array<ObservedParent>,
      cancellation:BundleWriteCancellation) {
    this.root = root;
    this.observed = observed;
    this.parents = parents;
    this.cancellation = cancellation;
  }

  public function start():Future<BundlePayloadOpenResult> {
    final trigger = new FutureTrigger<BundlePayloadOpenResult>();
    checkParent(0, trigger);
    return trigger.asFuture();
  }

  /** Confirms that every parent directory is still the observed directory. */
  function checkParent(index:Int, trigger:FutureTrigger<BundlePayloadOpenResult>):Void {
    final stop = SelectedFolderReader.streamStop(cancellation);
    if (stop != null) {
      trigger.trigger(Failure(stop));
      return;
    }
    if (index >= parents.length) {
      openFile(trigger);
      return;
    }
    final parent = parents[index];
    FolderFs.lstat(SelectedFolderReader.absolute(root, parent.segments), {bigint: true}, (error, stats) -> {
      if (error != null)
        trigger.trigger(Failure(problemFor(SelectedFolderReader.codeOf(error))));
      else if (!stats.isDirectory() || !SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(stats), parent.identity))
        trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceChanged)));
      else
        checkParent(index + 1, trigger);
    });
  }

  function openFile(trigger:FutureTrigger<BundlePayloadOpenResult>):Void {
    final path = SelectedFolderReader.absolute(root, observed.segments);
    FolderFs.open(path, SelectedFolderReader.openFlags(), (openError, descriptor) -> {
      if (openError != null) {
        trigger.trigger(Failure(problemFor(SelectedFolderReader.codeOf(openError))));
        return;
      }
      FolderFs.fstat(descriptor, {bigint: true}, (statError, stats) -> {
        if (statError != null)
          FolderFs.close(descriptor, _ -> trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed))));
        else if (!stats.isFile() || !SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(stats), observed.identity))
          FolderFs.close(descriptor, _ -> trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceChanged))));
        else {
          final reader:BundlePayloadReader = new FolderPayloadReader(descriptor, observed.identity, cancellation);
          trigger.trigger(Success(reader));
        }
      });
    });
  }

  /** A missing or replaced entry means the folder changed; the rest is a host failure. */
  static function problemFor(code:Null<String>):BundleWriteProblem
    return new BundleWriteProblem(switch code {
      case "ENOENT" | "ENOTDIR" | "ELOOP" | "EMLINK": BundleWriteProblemKind.SourceChanged;
      case _: BundleWriteProblemKind.SourceFailed;
    });
}

/** Streams one pinned file handle and proves at the end that it did not change. */
private class FolderPayloadReader implements BundlePayloadReader {
  final descriptor:Int;
  final identity:FolderIdentity;
  final cancellation:BundleWriteCancellation;
  var remaining:String;
  var active = false;
  var closeRequested = false;
  var closed = false;
  var cancelled = false;
  var finished = false;

  public function new(descriptor:Int, identity:FolderIdentity, cancellation:BundleWriteCancellation) {
    this.descriptor = descriptor;
    this.identity = identity;
    this.cancellation = cancellation;
    this.remaining = identity.size;
  }

  public function read(maxBytes:Int):Future<BundlePayloadReadResult> {
    final trigger = new FutureTrigger<BundlePayloadReadResult>();
    if (closed || closeRequested || active || maxBytes < 1) {
      trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed)));
      return trigger.asFuture();
    }
    final stop = cancelled ? new BundleWriteProblem(BundleWriteProblemKind.Cancelled) : SelectedFolderReader.streamStop(cancellation);
    if (stop != null) {
      trigger.trigger(Failure(stop));
      return trigger.asFuture();
    }
    if (finished) {
      trigger.trigger(Success({bytes: haxe.io.Bytes.alloc(0), endOfStream: true}));
      return trigger.asFuture();
    }
    active = true;
    final wanted = boundedLength(maxBytes);
    if (wanted == 0) {
      confirmUnchanged(Buffer.alloc(0), trigger);
      return trigger.asFuture();
    }
    final buffer = Buffer.alloc(wanted);
    FolderFs.read(descriptor, buffer, 0, wanted, null, (error, bytesRead, _) -> {
      if (error != null)
        settle(trigger, Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed)));
      else if (bytesRead < 1 || bytesRead > wanted)
        // The file ended before its observed size.
        settle(trigger, Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceChanged)));
      else {
        remaining = SelectedFolderReader.subtractDecimal(remaining, Std.string(bytesRead));
        final bytes = bytesRead == wanted ? buffer : buffer.slice(0, bytesRead);
        if (remaining == "0")
          confirmUnchanged(bytes, trigger);
        else
          settle(trigger, Success({bytes: bytes.hxToBytes(), endOfStream: false}));
      }
    });
    return trigger.asFuture();
  }

  public function requestCancellation():Void
    cancelled = true;

  public function close():Void {
    if (closed || closeRequested)
      return;
    closeRequested = true;
    if (!active)
      closeNow();
  }

  /** The last chunk is released only after the handle still matches the observation. */
  function confirmUnchanged(bytes:Buffer, trigger:FutureTrigger<BundlePayloadReadResult>):Void
    FolderFs.fstat(descriptor, {bigint: true}, (error, stats) -> {
      if (error != null)
        settle(trigger, Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed)));
      else if (!SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(stats), identity))
        settle(trigger, Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceChanged)));
      else {
        finished = true;
        settle(trigger, Success({bytes: bytes.hxToBytes(), endOfStream: true}));
      }
    });

  function settle(trigger:FutureTrigger<BundlePayloadReadResult>, result:BundlePayloadReadResult):Void {
    active = false;
    if (closeRequested)
      closeNow();
    trigger.trigger(result);
  }

  function closeNow():Void {
    if (closed)
      return;
    closed = true;
    FolderFs.close(descriptor, _ -> {});
  }

  function boundedLength(maxBytes:Int):Int {
    final cap = maxBytes < SelectedFolderReader.CHUNK_BYTES ? maxBytes : SelectedFolderReader.CHUNK_BYTES;
    return SelectedFolderReader.compareDecimal(remaining, Std.string(cap)) >= 0 ? cap : Std.parseInt(remaining);
  }
}

/** One read in progress. All state is private to this request. */
private class FolderWalk {
  final root:String;
  final limits:SelectedFolderLimits;
  final cancellation:BundleWriteCancellation;
  final seam:Null<SelectedFolderReadSeam>;
  final trigger:FutureTrigger<SelectedFolderReadResult>;
  final directories:Array<ObservedDirectory> = [];
  final files:Array<ObservedFile> = [];
  final buffer:Buffer = Buffer.alloc(SelectedFolderReader.CHUNK_BYTES);
  var entryCount = 0;
  var rootDevice = "";
  var totalBytes = "0";
  var textBytes = 0;
  var settled = false;

  public function new(root:String, limits:SelectedFolderLimits, cancellation:BundleWriteCancellation,
      seam:Null<SelectedFolderReadSeam>, trigger:FutureTrigger<SelectedFolderReadResult>) {
    this.root = root;
    this.limits = limits;
    this.cancellation = cancellation;
    this.seam = seam;
    this.trigger = trigger;
  }

  public function start():Void {
    if (stopped())
      return;
    FolderFs.lstat(root, {bigint: true}, (error, stats) -> {
      if (error != null)
        fail(new SelectedFolderProblem(switch SelectedFolderReader.codeOf(error) {
          case "ENOENT" | "ENOTDIR" | "ELOOP": RootMissing;
          case "EACCES" | "EPERM": Unreadable;
          case _: HostFailed;
        }));
      else if (stats.isSymbolicLink())
        fail(new SelectedFolderProblem(RootIsLink));
      else if (!stats.isDirectory())
        fail(new SelectedFolderProblem(RootNotDirectory));
      else if (!SelectedFolderReader.provable(stats))
        fail(new SelectedFolderProblem(IdentityUnavailable));
      else {
        rootDevice = stats.dev.toString();
        visitDirectory([], SelectedFolderReader.identityOf(stats), finalCheck);
      }
    });
  }

  /** Lists one directory, validates every name, then visits entries in sorted order. */
  function visitDirectory(segments:Array<String>, identity:FolderIdentity, done:Void->Void):Void {
    if (stopped())
      return;
    final relative = segments.join("/");
    FolderFs.readdir(SelectedFolderReader.absolute(root, segments), RawBytes, (error, rawNames) -> {
      if (error != null) {
        fail(hostProblem(SelectedFolderReader.codeOf(error), relative));
        return;
      }
      if (rawNames.length > limits.maxEntries - entryCount) {
        fail(new SelectedFolderProblem(LimitExceeded, relative, Entries));
        return;
      }
      entryCount += rawNames.length;
      final names:Array<String> = [];
      for (raw in rawNames)
        switch SelectedFolderReader.checkName(raw) {
          case NameRefused(kind):
            fail(new SelectedFolderProblem(kind, relative));
            return;
          case NameAccepted(name):
            names.push(name);
        }
      names.sort(compareStrings);
      if (names.length > 0 && segments.length >= limits.maxDepth) {
        fail(new SelectedFolderProblem(LimitExceeded, relative, Depth));
        return;
      }
      directories.push({
        path: relative,
        segments: segments,
        identity: identity,
        listing: SelectedFolderReader.listingOf(rawNames)
      });
      if (step(DirectoryListed, relative))
        visitEntries(segments, names, 0, done);
      else
        fail(new SelectedFolderProblem(HostFailed, relative));
    });
  }

  function visitEntries(parent:Array<String>, names:Array<String>, index:Int, done:Void->Void):Void {
    if (index >= names.length)
      done();
    else
      visitEntry(parent.concat([names[index]]), () -> visitEntries(parent, names, index + 1, done));
  }

  /** Classifies one entry without following it. */
  function visitEntry(segments:Array<String>, next:Void->Void):Void {
    if (stopped())
      return;
    final relative = segments.join("/");
    if (Buffer.byteLength(relative) > SelectedFolderReader.MAX_RELATIVE_PATH_BYTES) {
      // `byteLength` counts UTF-8 bytes, the unit the Bedrock inventory uses.
      fail(new SelectedFolderProblem(LimitExceeded, segments.slice(0, segments.length - 1).join("/"), PathBytes));
      return;
    }
    FolderFs.lstat(SelectedFolderReader.absolute(root, segments), {bigint: true}, (error, stats) -> {
      if (error != null)
        fail(hostProblem(SelectedFolderReader.codeOf(error), relative));
      else if (stats.isSymbolicLink())
        fail(new SelectedFolderProblem(LinkEntry, relative));
      else if (stats.dev.toString() != rootDevice)
        // A Windows volume mount point is not reported as a link.
        fail(new SelectedFolderProblem(OtherDisk, relative));
      else if (!SelectedFolderReader.provable(stats))
        fail(new SelectedFolderProblem(IdentityUnavailable, relative));
      else if (stats.isDirectory())
        visitDirectory(segments, SelectedFolderReader.identityOf(stats), next);
      else if (!stats.isFile())
        fail(new SelectedFolderProblem(SpecialEntry, relative));
      else
        observeFile(segments, relative, stats, next);
    });
  }

  function observeFile(segments:Array<String>, relative:String, stats:FolderStats, next:Void->Void):Void {
    final identity = SelectedFolderReader.identityOf(stats);
    if (SelectedFolderReader.compareDecimal(stats.nlink.toString(), "1") > 0) {
      fail(new SelectedFolderProblem(HardLinkedFile, relative));
      return;
    }
    if (SelectedFolderReader.compareDecimal(identity.size, limits.maxFileBytes) > 0) {
      fail(new SelectedFolderProblem(LimitExceeded, relative, FileBytes));
      return;
    }
    final nextTotal = SelectedFolderReader.addDecimal(totalBytes, identity.size);
    if (SelectedFolderReader.compareDecimal(nextTotal, limits.maxTotalBytes) > 0) {
      fail(new SelectedFolderProblem(LimitExceeded, relative, TotalBytes));
      return;
    }
    totalBytes = nextTotal;
    if (!step(EntryObserved, relative)) {
      fail(new SelectedFolderProblem(HostFailed, relative));
      return;
    }
    FolderFs.open(SelectedFolderReader.absolute(root, segments), SelectedFolderReader.openFlags(), (openError, descriptor) -> {
      if (openError != null) {
        fail(hostProblem(SelectedFolderReader.codeOf(openError), relative));
        return;
      }
      FolderFs.fstat(descriptor, {bigint: true}, (statError, opened) -> {
        if (statError != null)
          closeThenFail(descriptor, hostProblem(SelectedFolderReader.codeOf(statError), relative));
        else if (!opened.isFile() || !SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(opened), identity))
          closeThenFail(descriptor, new SelectedFolderProblem(ChangedDuringRead, relative));
        else if (!step(FileOpened, relative))
          closeThenFail(descriptor, new SelectedFolderProblem(HostFailed, relative));
        else {
          final name = segments[segments.length - 1].toLowerCase();
          final metadata = StringTools.endsWith(name, ".json");
          final wantsText = metadata
            && SelectedFolderReader.compareDecimal(identity.size, Std.string(limits.maxMetadataTextBytes)) <= 0;
          hashFile({
            descriptor: descriptor,
            segments: segments,
            relative: relative,
            identity: identity,
            hash: FolderCrypto.createHash("sha256"),
            text: wantsText ? [] : null,
            textState: wantsText ? Captured : (metadata ? TooLarge : NotMetadata),
            next: next
          }, "0");
        }
      });
    });
  }

  /** Reads one bounded chunk at a time from the pinned handle. */
  function hashFile(open:OpenFile, observedBytes:String):Void {
    final stop = cancellationProblem();
    if (stop != null) {
      closeThenFail(open.descriptor, stop);
      return;
    }
    FolderFs.read(open.descriptor, buffer, 0, SelectedFolderReader.CHUNK_BYTES, null, (error, bytesRead, _) -> {
      if (error != null) {
        closeThenFail(open.descriptor, hostProblem(SelectedFolderReader.codeOf(error), open.relative));
        return;
      }
      if (bytesRead < 1) {
        finishFile(open, observedBytes);
        return;
      }
      final chunk = buffer.slice(0, bytesRead);
      final total = SelectedFolderReader.addDecimal(observedBytes, Std.string(bytesRead));
      if (SelectedFolderReader.compareDecimal(total, open.identity.size) > 0) {
        closeThenFail(open.descriptor, new SelectedFolderProblem(ChangedDuringRead, open.relative));
        return;
      }
      open.hash.update(chunk);
      final text = open.text;
      if (text != null)
        // The walk reuses its read buffer, so retained text needs its own copy.
        text.push(Buffer.from(chunk));
      hashFile(open, total);
    });
  }

  /** Accepts the digest only if the handle still shows the first observation. */
  function finishFile(open:OpenFile, observedBytes:String):Void {
    if (observedBytes != open.identity.size) {
      closeThenFail(open.descriptor, new SelectedFolderProblem(ChangedDuringRead, open.relative));
      return;
    }
    FolderFs.fstat(open.descriptor, {bigint: true}, (statError, after) -> {
      if (statError != null) {
        closeThenFail(open.descriptor, hostProblem(SelectedFolderReader.codeOf(statError), open.relative));
        return;
      }
      if (!SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(after), open.identity)) {
        closeThenFail(open.descriptor, new SelectedFolderProblem(ChangedDuringRead, open.relative));
        return;
      }
      FolderFs.close(open.descriptor, closeError -> {
        if (closeError != null) {
          fail(new SelectedFolderProblem(HostFailed, open.relative));
          return;
        }
        var contentUtf8:Null<String> = null;
        var textState = open.textState;
        final text = open.text;
        if (text != null) {
          final bytes = Buffer.concat(text);
          if (!FolderBuffer.isUtf8(bytes))
            textState = NotUtf8;
          else if (bytes.length > limits.maxTotalMetadataTextBytes - textBytes) {
            fail(new SelectedFolderProblem(LimitExceeded, open.relative, MetadataTextTotal));
            return;
          } else {
            textBytes += bytes.length;
            contentUtf8 = bytes.toString("utf8");
          }
        }
        final file:SelectedFolderFile = {
          path: open.relative,
          sizeBytes: open.identity.size,
          sha256: 'sha256:${open.hash.digest("hex")}',
          contentUtf8: contentUtf8,
          textState: textState
        };
        files.push({segments: open.segments, identity: open.identity, file: Object.freeze(file)});
        if (step(FileHashed, open.relative))
          open.next();
        else
          fail(new SelectedFolderProblem(HostFailed, open.relative));
      });
    });
  }

  /** Repeats every listing and observation after all bytes were hashed. */
  function finalCheck():Void {
    if (step(BeforeFinalCheck, ""))
      recheckDirectory(0);
    else
      fail(new SelectedFolderProblem(HostFailed));
  }

  function recheckDirectory(index:Int):Void {
    if (stopped())
      return;
    if (index >= directories.length) {
      recheckFile(0);
      return;
    }
    final directory = directories[index];
    final path = SelectedFolderReader.absolute(root, directory.segments);
    FolderFs.lstat(path, {bigint: true}, (statError, stats) -> {
      if (statError != null || !stats.isDirectory()
        || !SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(stats), directory.identity)) {
        fail(new SelectedFolderProblem(ChangedDuringRead, directory.path));
        return;
      }
      FolderFs.readdir(path, RawBytes, (listError, rawNames) -> {
        if (listError != null || SelectedFolderReader.listingOf(rawNames) != directory.listing)
          fail(new SelectedFolderProblem(ChangedDuringRead, directory.path));
        else
          recheckDirectory(index + 1);
      });
    });
  }

  function recheckFile(index:Int):Void {
    if (stopped())
      return;
    if (index >= files.length) {
      succeed();
      return;
    }
    final observed = files[index];
    FolderFs.lstat(SelectedFolderReader.absolute(root, observed.segments), {bigint: true}, (error, stats) -> {
      if (error != null || !stats.isFile()
        || !SelectedFolderReader.sameIdentity(SelectedFolderReader.identityOf(stats), observed.identity))
        fail(new SelectedFolderProblem(ChangedDuringRead, observed.file.path));
      else
        recheckFile(index + 1);
    });
  }

  function succeed():Void {
    if (settled)
      return;
    settled = true;
    // Full-path order is independent of the order the filesystem listed names.
    files.sort((left, right) -> compareStrings(left.file.path, right.file.path));
    final directoryPaths = [for (directory in directories) if (directory.path != "") directory.path];
    directoryPaths.sort(compareStrings);
    final observation:SelectedFolderObservation = {
      files: Object.freeze([for (entry in files) entry.file]),
      directories: Object.freeze(directoryPaths),
      totalBytes: totalBytes
    };
    trigger.trigger(Success(new SelectedFolderSnapshot(root, Object.freeze(observation), files, directories)));
  }

  /**
   * Calls the test seam. This runs inside a filesystem callback, where a
   * thrown error would leave the read unsettled. `false` tells the caller to
   * close any open handle and fail once with `hostFailed`.
   */
  function step(step:SelectedFolderReadStep, path:String):Bool {
    final active = seam;
    if (active == null)
      return true;
    try {
      active.onStep(step, path);
      return true;
    } catch (_:haxe.Exception) {
      return false;
    }
  }

  /** Asks the caller's token. A token that throws ends the read as `hostFailed`. */
  function cancellationProblem():Null<SelectedFolderProblem> {
    try {
      return cancellation.isRequested() ? new SelectedFolderProblem(Cancelled) : null;
    } catch (_:haxe.Exception) {
      return new SelectedFolderProblem(HostFailed);
    }
  }

  function stopped():Bool {
    if (settled)
      return true;
    final stop = cancellationProblem();
    if (stop != null) {
      fail(stop);
      return true;
    }
    return false;
  }

  function fail(problem:SelectedFolderProblem):Void {
    if (settled)
      return;
    settled = true;
    trigger.trigger(Failure(problem));
  }

  function closeThenFail(descriptor:Int, problem:SelectedFolderProblem):Void
    FolderFs.close(descriptor, _ -> fail(problem));

  /**
   * Maps a Node error code observed after the first root check. An entry that
   * disappeared or became a link was changed by another program.
   */
  static function hostProblem(code:Null<String>, relative:String):SelectedFolderProblem
    return new SelectedFolderProblem(switch code {
      case "ENOENT" | "ENOTDIR" | "ELOOP" | "EMLINK": ChangedDuringRead;
      case "EACCES" | "EPERM": Unreadable;
      // Windows reports a file that another program does not share as `EBUSY`.
      case "EBUSY": InUse;
      case _: HostFailed;
    }, relative);
}

private typedef OpenFile = {
  final descriptor:Int;
  final segments:Array<String>;
  final relative:String;
  final identity:FolderIdentity;
  final hash:FolderHash;
  final text:Null<Array<Buffer>>;
  final textState:SelectedFolderTextState;
  final next:Void->Void;
}
