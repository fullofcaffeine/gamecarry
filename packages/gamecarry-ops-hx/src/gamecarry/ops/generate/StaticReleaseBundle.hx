package gamecarry.ops.generate;

import caf.protocol.Digest;
import haxe.io.Bytes;

/** Deterministic store-only ZIP and its canonical embedded manifest. **/
typedef StaticReleaseBundle = {
	final entries:Array<ReleaseManifestEntry>;
	final manifestBytes:Bytes;
	final manifestDigest:Digest;
	final archiveBytes:Bytes;
	final archiveDigest:Digest;
}
