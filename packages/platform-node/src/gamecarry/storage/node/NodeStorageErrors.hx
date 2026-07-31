package gamecarry.storage.node;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageError.StorageOperation;

/** Converts host-specific failures without copying native paths into diagnostics. */
class NodeStorageErrors {
  public static function fromNode(
    native:NodeJsError,
    operation:StorageOperation,
    providerId:String,
    ?objectId:String
  ):StorageError {
    final code:Null<String> = js.Syntax.code("{0}.code ?? null", native);
    final classification = classify(code);
    return new StorageError(
      classification.code,
      operation,
      classification.retry,
      classification.message,
      providerId,
      objectId
    );
  }

  static function classify(code:Null<String>):{
    code:StorageErrorCode,
    retry:RetryAdvice,
    message:String
  } {
    return switch code {
      case "ENOENT": result(NotFound, Never, "The storage object does not exist.");
      case "EEXIST": result(AlreadyExists, AfterUserAction, "A storage object already uses that name.");
      case "EACCES" | "EPERM" | "ELOOP": result(AccessDenied, AfterUserAction, "The operating system denied this storage operation.");
      case "ENOSPC" | "EDQUOT": result(InsufficientSpace, AfterSpaceFreed, "The destination does not have enough writable space.");
      case "EBUSY" | "EAGAIN" | "EMFILE" | "ENFILE": result(Busy, Backoff, "The storage resource is temporarily busy.");
      case "EINTR": result(Interrupted, Immediate, "The storage operation was interrupted before completion.");
      case "EXDEV" | "ENOTSUP" | "EOPNOTSUPP" | "ENOSYS": result(Unsupported, Never, "The destination does not support this storage operation.");
      case "EINVAL" | "ENAMETOOLONG": result(InvalidRequest, Never, "The operating system rejected the storage request.");
      default: result(Io, Backoff, "The storage provider reported an I/O failure.");
    }
  }

  static inline function result(code:StorageErrorCode, retry:RetryAdvice, message:String)
    return {code: code, retry: retry, message: message};
}
