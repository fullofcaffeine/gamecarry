package gamecarry.storage;

import gamecarry.storage.StorageTypes.StoragePromise;
import js.lib.Promise;
import tink.core.Outcome;

class StorageResults {
  public static function success<T>(value:T):StoragePromise<T>
    return Promise.resolve(Success(value));

  public static function failure<T>(error:StorageError):StoragePromise<T>
    return Promise.resolve(Failure(error));
}
