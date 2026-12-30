package expohx.document;

import expohx.document.DocumentTypes.DocumentArrivalResult;
import expohx.document.DocumentTypes.DocumentHandOverResult;
import expohx.document.DocumentTypes.DocumentNativeFailure;
import expohx.document.DocumentTypes.DocumentSaveResult;
import expohx.document.DocumentTypes.DocumentOpenResult;
import expohx.document.DocumentTypes.DocumentSelectionRequest;
import expohx.document.DocumentTypes.DocumentSelectionResult;
import expohx.document.DocumentTypes.DocumentShareResult;
import expohx.document.DocumentTypes.DocumentValidationFailure;
import expohx.document.DocumentTypes.LocalDocument;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerResult;
import genes.ts.Unknown;
import js.lib.Promise;

/**
 * Validates Expo document results and grants narrow local-file capabilities.
 *
 * A selected URI is not treated as a path. Selection succeeds only when
 * DocumentPicker reports one cached file and FileSystem independently confirms
 * that the same `file://` URI exists with a bounded, stable size.
 */
private typedef ExpoDocumentCapabilityData = {
  final host:ExpoDocumentHost;
}

abstract ExpoDocumentCapabilities(ExpoDocumentCapabilityData) {
  public inline function new(host:ExpoDocumentHost)
    this = {host: host};

  public function select(
    request:DocumentSelectionRequest
  ):Promise<DocumentSelectionResult> {
    final requestFailure = validateRequest(request);
    if (requestFailure != null)
      return Promise.resolve(DocumentSelectionResult.Invalid(requestFailure));

    return this.host.select({
      type: request.mimeTypes.copy(),
      copyToCacheDirectory: true,
      multiple: false,
      base64: false
    }).then(result -> admitSelection(result, request.maximumBytes)).then(
      result -> result,
      (_rejection:Unknown) -> DocumentSelectionResult.NativeFailure(
        DocumentNativeFailure.SelectionFailed
      )
    );
  }

  public function share(document:LocalDocument):Promise<DocumentShareResult> {
    return this.host.isSharingAvailable().then(
      available -> available
        ? this.host.share(document.trustedUri(), document.mimeType).then(
            _ -> DocumentShareResult.Shared,
            (_rejection:Unknown) -> DocumentShareResult.NativeFailure(
              DocumentNativeFailure.SharingFailed
            )
          )
        : Promise.resolve(DocumentShareResult.SharingUnavailable),
      (_rejection:Unknown) -> DocumentShareResult.NativeFailure(
        DocumentNativeFailure.SharingCheckFailed
      )
    );
  }

  /**
   * Deletes the copy that the document picker made. It returns `false` for a
   * file that the application made, and it never deletes the original.
   */
  public function discard(document:LocalDocument):Bool {
    if (!document.isPickedCopy())
      return false;
    return try {
      this.host.remove(document.trustedUri());
      true;
    } catch (_:haxe.Exception) false;
  }

  /**
   * Deletes the picked copies from an earlier start. Call it before the first
   * selection, because it also deletes a copy that is in use.
   */
  public function discardAll():Bool
    return try {
      this.host.removePickedCopies();
      true;
    } catch (_:haxe.Exception) false;

  public function openRead(document:LocalDocument):Promise<DocumentOpenResult> {
    return this.host.openRead(document.trustedUri()).then(
      reader -> DocumentOpenResult.Opened(
        new DocumentReader(reader, document.sizeBytes)
      ),
      (_rejection:Unknown) -> DocumentOpenResult.NativeFailure(
        DocumentNativeFailure.OpenFailed
      )
    );
  }

  /**
   * Admits the one file that another application sent.
   *
   * `address` is the address that started the application, or one that came
   * later. A `content://` address is an "Open with" request. The address
   * `<scheme>://expo-sharing` says that a share waits in Expo Sharing.
   *
   * Another application selects every value here, so each one is hostile input.
   * A shared text or link is refused before Expo resolves it, because Expo would
   * use the network for a link. The copy itself has no limit in Expo: this
   * function measures the copy afterwards, and deletes one that is too large.
   */
  public function arrival(address:Null<String>, maximumBytes:Float):Promise<DocumentArrivalResult> {
    if (address == null || maximumBytes <= 0 || !isSafeWholeByteCount(maximumBytes))
      return Promise.resolve(Nothing);
    final source:String = address;
    if (StringTools.startsWith(source, "content://")) {
      final name = nameOfAddress(source);
      // Save and Share use the cache filename. Keep only a simple extension,
      // never a provider-controlled path or basename.
      final extension = ~/\.[A-Za-z0-9]{1,16}$/;
      final suffix = extension.match(name) ? extension.matched(0) : ".bin";
      return this.host.copyIn(source, suffix).then(local -> admitCopy(local, name, maximumBytes),
        (_rejection:Unknown) -> Refused(NotReadable));
    }
    if (StringTools.startsWith(source, "file:"))
      // Only broad storage access could read it, and the application never asks for that.
      return Promise.resolve(Refused(NotReadable));
    final marker = source.substring(source.indexOf("://") + 3);
    if (source.indexOf("://") < 1 || (marker != "expo-sharing" && marker != "expo-sharing/"))
      return Promise.resolve(Nothing);
    final shared = try this.host.sharedPayloads() catch (_:haxe.Exception) [];
    if (shared.length != 1)
      return Promise.resolve(Refused(shared.length == 0 ? NotReadable : SeveralFiles));
    if (shared[0].shareType != "file" || !StringTools.startsWith(shared[0].value, "content://"))
      return Promise.resolve(Refused(NotAFile));
    return this.host.resolveShared().then(resolved -> {
      final copy = resolved.length == 1 ? resolved[0].contentUri : null;
      final name = resolved.length == 1 ? resolved[0].originalName : null;
      final local = copy == null ? "" : localAddress(copy);
      local == "" ? Refused(NotReadable) : admitCopy(local, cleanName(name == null ? "" : name), maximumBytes);
    }, (_rejection:Unknown) -> Refused(NotReadable));
  }

  /** Java writes `file:/path` for a local file. The result is `file:///path`, or empty for another address. */
  static function localAddress(address:String):String {
    if (!StringTools.startsWith(address, "file:/"))
      return "";
    var start = "file:".length;
    while (address.charAt(start) == "/")
      start++;
    return "file:///" + address.substring(start);
  }

  /** Deletes the copies of earlier "Open with" requests. Call it at the start, before `arrival`. */
  public function forgetArrivals():Void
    try this.host.forgetCopies() catch (_:haxe.Exception) {}

  /**
   * Asks the system to open the document in another application, with the right
   * to read this one file. `HandedOver` does not say what the other application did.
   */
  public function handOver(document:LocalDocument, mimeType:String):Promise<DocumentHandOverResult>
    return this.host.handOver(document.trustedUri(), mimeType).then(_ -> DocumentHandOverResult.HandedOver,
      (_rejection:Unknown) -> DocumentHandOverResult.NotStarted);

  /** Copies the document into a folder that the person selects in the system picker. */
  public function saveCopy(document:LocalDocument):Promise<DocumentSaveResult>
    return this.host.saveCopy(document.trustedUri()).then(saved -> saved ? DocumentSaveResult.Saved : DocumentSaveResult.NoFolderSelected,
      (_rejection:Unknown) -> DocumentSaveResult.NativeFailure(DocumentNativeFailure.SaveFailed));

  function admitCopy(local:String, name:String, maximumBytes:Float):DocumentArrivalResult {
    if (!StringTools.startsWith(local, "file:///"))
      return Refused(NotReadable);
    final info = try this.host.inspect(local) catch (_:haxe.Exception) null;
    if (info == null || !info.exists || (info.uri != null && info.uri != local))
      return Refused(NotReadable);
    final size = classifySize(info.size);
    return switch size {
      case PresentSize(value) if (value <= maximumBytes): Arrived(new LocalDocument(local, name, value, null, false));
      case PresentSize(_):
        try this.host.remove(local) catch (_:haxe.Exception) {}
        Refused(TooLarge(maximumBytes));
      case MissingSizeValue | InvalidSizeValue: Refused(NotReadable);
    };
  }

  /** The last part of an address, when it looks like the name of a file. The result can be empty. */
  static function nameOfAddress(address:String):String {
    final path = address.split("#")[0].split("?")[0];
    final last = path.substring(path.lastIndexOf("/") + 1);
    final decoded = try StringTools.urlDecode(last) catch (_:haxe.Exception) "";
    // A document provider writes `primary:Download/My world.gpb`.
    final name = decoded.substring(Std.int(Math.max(decoded.lastIndexOf("/"), decoded.lastIndexOf(":"))) + 1);
    return name.indexOf(".") > 0 ? cleanName(name) : "";
  }

  /** One name without a folder and without a control character, of at most 255 characters. */
  static function cleanName(name:String):String {
    final safe = new StringBuf();
    for (index in 0...Std.int(Math.min(name.length, 255))) {
      final code = StringTools.fastCodeAt(name, index);
      if (code >= 0x20 && code != 0x7f && code != "/".code && code != "\\".code)
        safe.addChar(code);
    }
    final text = safe.toString();
    var start = 0;
    var end = text.length;
    while (start < end && text.charAt(start) == " ")
      start++;
    while (end > start && text.charAt(end - 1) == " ")
      end--;
    final name = text.substring(start, end);
    return name == "." || name == ".." ? "" : name;
  }

  function admitSelection(
    result:NativeDocumentPickerResult,
    maximumBytes:Float
  ):DocumentSelectionResult {
    if (result.canceled)
      return result.assets == null
        ? Cancelled
        : Invalid(InconsistentCancellation);

    if (result.assets == null || result.assets.length != 1)
      return Invalid(WrongSelectionCount);

    final asset = result.assets[0];
    if (asset.name.length == 0)
      return Invalid(EmptyName);
    if (asset.uri.length == 0)
      return Invalid(EmptyUri);
    if (!StringTools.startsWith(asset.uri, "file://"))
      return Invalid(NotAppLocalFileUri);

    final selectedBytes = switch classifySize(asset.size) {
      case InvalidSizeValue: return Invalid(InvalidSize);
      case PresentSize(value) if (value > maximumBytes):
        return Invalid(SizeLimitExceeded(maximumBytes));
      case PresentSize(value): value;
      case MissingSizeValue: -1.0;
    };

    final observed = this.host.inspect(asset.uri);
    if (!observed.exists)
      return Invalid(MissingLocalCopy);
    if (observed.uri != null && observed.uri != asset.uri)
      return Invalid(NotAppLocalFileUri);

    final observedSize = switch classifySize(observed.size) {
      case MissingSizeValue: return Invalid(MissingSize);
      case InvalidSizeValue: return Invalid(InvalidSize);
      case PresentSize(value): value;
    };
    if (observedSize > maximumBytes)
      return Invalid(SizeLimitExceeded(maximumBytes));
    if (selectedBytes >= 0 && selectedBytes != observedSize)
      return Invalid(SizeChanged(selectedBytes, observedSize));

    return Selected(new LocalDocument(
      asset.uri,
      asset.name,
      observedSize,
      normalizeOptional(asset.mimeType),
      true
    ));
  }

  static function validateRequest(
    request:DocumentSelectionRequest
  ):Null<DocumentValidationFailure> {
    if (request.maximumBytes <= 0
      || !isSafeWholeByteCount(request.maximumBytes))
      return InvalidMaximumSize;
    if (request.mimeTypes.length == 0)
      return EmptyMimeTypes;
    for (mimeType in request.mimeTypes)
      if (mimeType.length == 0)
        return EmptyMimeTypes;
    return null;
  }

  static function classifySize(value:Null<Float>):SizeClassification {
    return switch value {
      case null: MissingSizeValue;
      case present: classifyPresentSize(present);
    };
  }

  static function classifyPresentSize(value:Float):SizeClassification {
    if (value < 0 || !isSafeWholeByteCount(value))
      return InvalidSizeValue;
    return PresentSize(value);
  }

  static function isSafeWholeByteCount(value:Float):Bool
    return Math.isFinite(value)
      && value <= 9007199254740991.0
      && Math.floor(value) == value;

  static function normalizeOptional(value:Null<String>):Null<String>
    return value == null || value.length == 0 ? null : value;
}

private enum SizeClassification {
  MissingSizeValue;
  InvalidSizeValue;
  PresentSize(value:Float);
}
