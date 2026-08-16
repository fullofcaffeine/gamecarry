package expohx.document;

import expohx.document.DocumentTypes.DocumentNativeFailure;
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
        ? this.host.share(document.trustedUri()).then(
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
      normalizeOptional(asset.mimeType)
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
