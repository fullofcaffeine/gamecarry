package gamecarry.ops.generate;

import caf.protocol.Digest;
import caf.protocol.MediaType;

/** Canonical identity for one admitted regular file. **/
typedef ReleaseManifestEntry = {
	final path:String;
	final byteLength:Int;
	final digest:Digest;
	final mediaType:MediaType;
}
