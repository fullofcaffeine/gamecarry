package expohx.document;

import haxe.io.Bytes;

/** A request to select one document and copy it into the app cache. */
typedef DocumentSelectionRequest = {
  final mimeTypes:Array<String>;
  final maximumBytes:Float;
}

private typedef LocalDocumentData = {
  final uri:String;
  final name:String;
  final sizeBytes:Float;
  final mimeType:Null<String>;

  /** True for the copy that the document picker made. The person has the original. */
  final isPickedCopy:Bool;
}

/** A closed file in the storage of the application: a selected copy, or a file that the application made. */
@:allow(expohx.document.ExpoDocumentCapabilities)
@:allow(expohx.document.AppStorage)
@:allow(expohx.document.AppFolder)
abstract LocalDocument(LocalDocumentData) {
  public var name(get, never):String;
  public var sizeBytes(get, never):Float;
  public var mimeType(get, never):Null<String>;

  private inline function new(
    uri:String,
    name:String,
    sizeBytes:Float,
    mimeType:Null<String>,
    isPickedCopy:Bool
  ) this = {
    uri: uri,
    name: name,
    sizeBytes: sizeBytes,
    mimeType: mimeType,
    isPickedCopy: isPickedCopy
  };

  inline function get_name():String return this.name;
  inline function get_sizeBytes():Float return this.sizeBytes;
  inline function get_mimeType():Null<String> return this.mimeType;

  @:allow(expohx.document.ExpoDocumentCapabilities)
  @:allow(expohx.document.AppStorage)
  @:allow(expohx.document.AppFolder)
  private inline function trustedUri():String return this.uri;

  @:allow(expohx.document.ExpoDocumentCapabilities)
  private inline function isPickedCopy():Bool return this.isPickedCopy;
}

/** Exact validation failures at the Expo document boundary. */
enum DocumentValidationFailure {
  InvalidMaximumSize;
  EmptyMimeTypes;
  InconsistentCancellation;
  WrongSelectionCount;
  EmptyName;
  EmptyUri;
  NotAppLocalFileUri;
  MissingLocalCopy;
  MissingSize;
  InvalidSize;
  SizeLimitExceeded(maximumBytes:Float);
  SizeChanged(selectedBytes:Float, observedBytes:Float);
}

/** A native action failed without exposing an untrusted rejection value. */
enum DocumentNativeFailure {
  SelectionFailed;
  OpenFailed;
  ReadFailed;
  CloseFailed;
  SharingCheckFailed;
  SharingFailed;
  SaveFailed;
}

/** Truthful result of one document selection request. */
enum DocumentSelectionResult {
  Selected(document:LocalDocument);
  Cancelled;
  Invalid(failure:DocumentValidationFailure);
  NativeFailure(failure:DocumentNativeFailure);
}

/** Truthful result of one share request. */
enum DocumentShareResult {
  Shared;
  SharingUnavailable;
  NativeFailure(failure:DocumentNativeFailure);
}

/** Why a file from another application was not admitted. */
enum DocumentArrivalRefusal {
  /** A text, a link, or an address that is no `content://` address. */
  NotAFile;

  SeveralFiles;

  /** The other application gave no file, or the copy failed. */
  NotReadable;

  TooLarge(maximumBytes:Float);
}

/** What another application sent with "Open with" or with a share. */
enum DocumentArrivalResult {
  /** The address that started the application has no file for it. */
  Nothing;

  Arrived(document:LocalDocument);
  Refused(reason:DocumentArrivalRefusal);
}

/**
 * Result of a request to open a document in another application.
 *
 * `HandedOver` says that the system started an application for the file. It
 * does not say what that application did with the file.
 */
enum DocumentHandOverResult {
  HandedOver;

  /** No application took the file, or the system refused the request. */
  NotStarted;
}

/** Result of a copy into a folder that the person selects. */
enum DocumentSaveResult {
  Saved;

  /** The person closed the folder picker. */
  NoFolderSelected;

  NativeFailure(failure:DocumentNativeFailure);
}

/** Result of opening a bounded reader for one admitted local document. */
enum DocumentOpenResult {
  Opened(reader:DocumentReader);
  NativeFailure(failure:DocumentNativeFailure);
}

/** A copied byte chunk and whether it reaches the admitted file size. */
typedef DocumentReadChunk = {
  final bytes:Bytes;
  final end:Bool;
}

/** Closed failure vocabulary for a bounded reader. */
enum DocumentReadFailure {
  InvalidReadSize;
  ReaderBusy;
  ReaderClosed;
  ReaderFailed;
  UnexpectedEnd;
  OversizedNativeChunk(requestedBytes:Int, receivedBytes:Int);
  ReadPastAdmittedSize;
  NativeFailure(failure:DocumentNativeFailure);
}

enum DocumentReadResult {
  Read(chunk:DocumentReadChunk);
  Failure(failure:DocumentReadFailure);
}

enum DocumentCloseResult {
  Closed;
  AlreadyClosed;
  ReaderBusy;
  NativeFailure(failure:DocumentNativeFailure);
}
