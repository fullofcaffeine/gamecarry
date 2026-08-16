package gamecarry.storage;

import gamecarry.storage.StorageTypes.StorageCapacity;
import gamecarry.storage.StorageTypes.StorageCreateRequest;
import gamecarry.storage.StorageTypes.StorageFinalizeResult;
import gamecarry.storage.StorageTypes.StorageListOptions;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectStat;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageProviderCapabilities;
import gamecarry.storage.StorageTypes.StorageAck;

/**
 * Destination port used by the engine. The core can hold logical references
 * and stream bytes, but only an adapter owns filesystem paths or cloud URLs.
 */
interface StorageProvider {
  function capabilities():StorageProviderCapabilities;
  function capacity():StoragePromise<StorageCapacity>;
  function create(request:StorageCreateRequest):StoragePromise<StorageWriteSession>;
  function read(object:StorageObjectRef):StoragePromise<StorageReadSession>;
  function list(options:StorageListOptions):StoragePromise<Array<StorageObjectStat>>;
  function stat(object:StorageObjectRef):StoragePromise<StorageObjectStat>;
  function deletePartial(partial:StorageObjectRef):StoragePromise<StorageAck>;
  /** Deletes one exact final object. It never accepts a partial reference. */
  function deleteFinal(object:StorageObjectRef):StoragePromise<StorageAck>;
  function atomicFinalize(partial:StorageObjectRef):StoragePromise<StorageFinalizeResult>;
}
