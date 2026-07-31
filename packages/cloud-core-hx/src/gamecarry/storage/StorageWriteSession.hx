package gamecarry.storage;

import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import tink.Chunk;
import gamecarry.storage.StorageTypes.StorageAck;

interface StorageWriteSession {
  public final partial:StorageObjectRef;

  /** The session accepts one bounded chunk at a time and never owns a full bundle. */
  function write(bytes:Chunk):StoragePromise<StorageAck>;
  function flush():StoragePromise<StorageAck>;
  function close():StoragePromise<StorageAck>;
}
