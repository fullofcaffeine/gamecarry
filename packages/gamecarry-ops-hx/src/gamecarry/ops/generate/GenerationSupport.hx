package gamecarry.ops.generate;

import caf.protocol.Digest;
import caf.protocol.Outcome;
import haxe.crypto.Sha256;
import haxe.io.Bytes;

/** Small byte-identity helpers shared by the pure generators. **/
function digestBytes(bytes:Bytes):Digest {
	return switch Digest.create("sha256:" + Sha256.make(bytes).toHex()) {
		case Ok(value): value;
		case Err(_): throw "SHA-256 digest construction failed";
	}
}

function copied(bytes:Bytes):Bytes {
	return bytes.sub(0, bytes.length);
}
