package gamecarry.storage;

/** Stable categories that callers can handle without parsing an OS message. */
enum abstract StorageErrorCode(String) from String to String {
  final InvalidRequest = "invalidRequest";
  final InvalidReference = "invalidReference";
  final NotFound = "notFound";
  final AlreadyExists = "alreadyExists";
  final AccessDenied = "accessDenied";
  final InsufficientSpace = "insufficientSpace";
  final Busy = "busy";
  final Interrupted = "interrupted";
  final Unsupported = "unsupported";
  final SessionClosed = "sessionClosed";
  final Io = "io";
}

/** Advice is explicit because retrying access-denied or no-space forever is harmful. */
enum abstract RetryAdvice(String) from String to String {
  final Never = "never";
  final Immediate = "immediate";
  final Backoff = "backoff";
  final AfterUserAction = "afterUserAction";
  final AfterSpaceFreed = "afterSpaceFreed";
}

enum abstract StorageOperation(String) from String to String {
  final OpenProvider = "openProvider";
  final Capacity = "capacity";
  final Create = "create";
  final Read = "read";
  final List = "list";
  final Stat = "stat";
  final Write = "write";
  final Flush = "flush";
  final Close = "close";
  final DeletePartial = "deletePartial";
  final DeleteFinal = "deleteFinal";
  final AtomicFinalize = "atomicFinalize";
  final SyncDirectory = "syncDirectory";
}

/**
 * A provider diagnostic intentionally omits native paths and raw exceptions.
 * Those may contain usernames, mounted-share names, or provider credentials.
 */
class StorageError {
  public final code:StorageErrorCode;
  public final operation:StorageOperation;
  public final retry:RetryAdvice;
  public final message:String;
  public final providerId:String;
  public final objectId:Null<String>;

  public function new(
    code:StorageErrorCode,
    operation:StorageOperation,
    retry:RetryAdvice,
    message:String,
    providerId:String,
    ?objectId:String
  ) {
    this.code = code;
    this.operation = operation;
    this.retry = retry;
    this.message = message;
    this.providerId = providerId;
    this.objectId = objectId;
  }

  public function toString():String
    return '$operation/$code: $message';
}
