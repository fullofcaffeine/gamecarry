package gamecarry.storage;

import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageReadChunk;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageAck;

interface StorageReadSession {
  public final object:StorageObjectRef;

  /** Reads at most maxBytes. A zero-byte final chunk marks end-of-stream. */
  function read(maxBytes:Int):StoragePromise<StorageReadChunk>;
  function close():StoragePromise<StorageAck>;
}
