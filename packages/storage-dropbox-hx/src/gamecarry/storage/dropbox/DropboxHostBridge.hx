package gamecarry.storage.dropbox;

import gamecarry.storage.dropbox.DropboxTypes.DropboxFailure;
import gamecarry.storage.dropbox.DropboxTypes.DropboxResult;
import tink.core.Outcome;

/**
 * Small runtime bridge for the official Dropbox SDK host.
 *
 * The TypeScript host uses these functions to construct Haxe outcomes. It
 * never constructs Haxe enum objects by hand.
 */
@:expose
@:genes.moduleFunction("dropboxSuccess")
function dropboxSuccess<T>(value:T):DropboxResult<T>
  return Success(value);

@:expose
@:genes.moduleFunction("dropboxFailure")
function dropboxFailure<T>(problem:DropboxFailure):DropboxResult<T>
  return Failure(problem);
