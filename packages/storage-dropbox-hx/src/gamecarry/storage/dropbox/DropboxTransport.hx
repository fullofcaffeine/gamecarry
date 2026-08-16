package gamecarry.storage.dropbox;

import gamecarry.storage.dropbox.DropboxTypes.DropboxDownloadChunk;
import gamecarry.storage.dropbox.DropboxTypes.DropboxDownloadId;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFile;
import gamecarry.storage.dropbox.DropboxTypes.DropboxPromise;
import gamecarry.storage.dropbox.DropboxTypes.DropboxSpace;
import gamecarry.storage.dropbox.DropboxTypes.DropboxUploadId;
import tink.Chunk;

/**
 * Trusted host seam for Dropbox network and OAuth behavior.
 *
 * A desktop or mobile host validates SDK responses before it implements this
 * interface. Raw access tokens, refresh tokens, SDK unions, and HTTP bodies do
 * not enter the Haxe storage adapter.
 */
interface DropboxTransport {
  function space():DropboxPromise<DropboxSpace>;
  function startUpload():DropboxPromise<DropboxUploadId>;
  function appendUpload(uploadId:DropboxUploadId, offsetBytes:String, bytes:Chunk):DropboxPromise<String>;
  /** Commits with Dropbox `add` mode and `autorename=false`, then validates the returned file and content hash. */
  function finishUpload(uploadId:DropboxUploadId, offsetBytes:String, finalName:String):DropboxPromise<DropboxFile>;
  /** Forgets the local session reference. Dropbox expires the unfinished server session. */
  function discardUpload(uploadId:DropboxUploadId):DropboxPromise<Bool>;
  function stat(objectId:String):DropboxPromise<DropboxFile>;
  /** Returns all validated file entries after the host follows every cursor. */
  function listAll():DropboxPromise<Array<DropboxFile>>;
  /** Opens a bounded stream whose host validates Dropbox's full content hash before clean EOF. */
  function openDownload(objectId:String):DropboxPromise<DropboxDownloadId>;
  function readDownload(downloadId:DropboxDownloadId, maxBytes:Int):DropboxPromise<DropboxDownloadChunk>;
  function closeDownload(downloadId:DropboxDownloadId):DropboxPromise<Bool>;
  function deleteFile(objectId:String):DropboxPromise<Bool>;
}
