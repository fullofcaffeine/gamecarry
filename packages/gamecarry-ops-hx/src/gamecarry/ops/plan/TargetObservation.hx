package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;

/**
	Fresh native evidence about one exact target.

	Observation is deliberately outside authored CML. Its provenance explains
	where the fact came from; it does not grant permission to mutate the target.
**/
typedef TargetObservation = {
	final id:CafId;
	final target:ScopeRef;
	final targetFingerprint:Digest;
	final observedAt:Rfc3339Timestamp;
	final validUntil:Rfc3339Timestamp;
	final evidenceDigest:Digest;
	final observedArtifactSetDigest:Null<Digest>;
	final provenance:Array<ProvenanceRef>;
}
