package gamecarry.storage;

import js.lib.Promise;
import tink.Chunk;
import tink.core.Outcome;

typedef StorageResult<T> = Outcome<T, StorageError>;
typedef StoragePromise<T> = Promise<StorageResult<T>>;

/** Exact success token for operations that return no additional payload. */
@:ts.type("'done'")
enum abstract StorageAck(String) from String to String {
  final Done = "done";
}

enum abstract StorageObjectState(String) from String to String {
  final Partial = "partial";
  final Final = "final";
}

/** Atomicity describes publication visibility, not prior content verification. */
enum abstract FinalizeAtomicity(String) from String to String {
  final AtomicCreateIfAbsent = "atomicCreateIfAbsent";
  final ProviderCommit = "providerCommit";
  final BestEffort = "bestEffort";
  final Unsupported = "unsupported";
}

enum abstract CapacityPrecision(String) from String to String {
  final Exact = "exact";
  final Estimated = "estimated";
  final Unknown = "unknown";
}

/**
 * This is a provider-owned logical reference, not a local path or cloud URL.
 * Every provider must reject references carrying another provider's ID.
 */
typedef StorageObjectRef = {
  final providerId:String;
  final objectId:String;
  final displayName:String;
  final state:StorageObjectState;
}

typedef StorageCreateRequest = {
  /** One logical filename. Provider path separators are never accepted. */
  final finalName:String;
  /** Canonical unsigned base-10 bytes, or null when not measured yet. */
  final expectedSizeBytes:Null<String>;
}

typedef StorageProviderCapabilities = {
  final providerId:String;
  final canCreate:Bool;
  final canRead:Bool;
  final canList:Bool;
  final canStat:Bool;
  final canDeletePartial:Bool;
  final canDeleteFinal:Bool;
  final streamsBytes:Bool;
  final partialsDiscoverable:Bool;
  final finalizeAtomicity:FinalizeAtomicity;
}

typedef StorageCapacity = {
  final precision:CapacityPrecision;
  /** Canonical unsigned base-10 bytes when known. */
  final availableBytes:Null<String>;
  final totalBytes:Null<String>;
}

typedef StorageObjectStat = {
  final object:StorageObjectRef;
  /** Canonical unsigned base-10 bytes. */
  final sizeBytes:String;
}

typedef StorageListOptions = {
  final includeFinal:Bool;
  final includePartial:Bool;
}

typedef StorageReadChunk = {
  final bytes:Chunk;
  final endOfStream:Bool;
}

typedef StorageFinalizeResult = {
  final object:StorageObjectRef;
  final atomicity:FinalizeAtomicity;
  /** A valid final object exists even when a leftover partial still needs cleanup. */
  final cleanupPending:Bool;
  final partial:Null<StorageObjectRef>;
  final cleanupError:Null<StorageError>;
}
