package gamecarry.ops.generate;

import caf.protocol.ArtifactBytes;
import caf.protocol.Digest;
import caf.system.generated_artifact_lineage.GeneratedArtifactLineage;
import haxe.io.Bytes;

/** One verified output and its one-to-one canonical Cafetera lineage record. **/
typedef GeneratedOutput = {
	final artifact:ArtifactBytes;
	final lineage:GeneratedArtifactLineage;
	final lineageBytes:Bytes;
	final lineageDigest:Digest;
}
