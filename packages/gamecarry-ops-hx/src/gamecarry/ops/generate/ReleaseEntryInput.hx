package gamecarry.ops.generate;

import caf.protocol.Digest;
import caf.protocol.MediaType;
import haxe.io.Bytes;

/** One caller-supplied release entry before fail-closed archive admission. **/
typedef ReleaseEntryInput = {
	final path:String;
	final kind:ReleaseEntryKind;
	final bytes:Bytes;
	final expectedDigest:Digest;
	final mediaType:MediaType;
}
