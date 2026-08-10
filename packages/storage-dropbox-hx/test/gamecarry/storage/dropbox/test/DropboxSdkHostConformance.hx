package gamecarry.storage.dropbox.test;

import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.conformance.StorageProviderConformance.verifyStorageProvider;
import gamecarry.storage.dropbox.DropboxStorageProvider;
import gamecarry.storage.dropbox.DropboxTransport;
import js.lib.Promise;

/** Runs the shared provider contract against a native Dropbox transport. */
@:expose
@:genes.moduleFunction("verifyDropboxSdkHost")
function verifyDropboxSdkHost(transport:DropboxTransport):Promise<StorageAck>
  return verifyStorageProvider(new DropboxStorageProvider("dropbox-sdk-host", transport), {
    providerId: "dropbox-sdk-host",
    finalizeAtomicity: ProviderCommit
  });
