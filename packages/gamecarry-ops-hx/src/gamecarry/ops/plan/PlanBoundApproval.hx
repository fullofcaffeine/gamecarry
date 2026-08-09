package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;

/**
	Owner disposition bound to one exact change plan and validity window.

	The approver provenance is a digest-bound claim, not authentication. A future
	trusted action host must establish and admit the operator identity before an
	executor may treat this value as permission.
**/
typedef PlanBoundApproval = {
	final id:CafId;
	final planDigest:Digest;
	final desiredPlanDigest:Digest;
	final target:ScopeRef;
	final targetFingerprint:Digest;
	final observationDigest:Digest;
	final artifactSetDigest:Digest;
	final effects:Array<EffectRef>;
	final approvedBy:ProvenanceRef;
	final approvedAt:Rfc3339Timestamp;
	final expiresAt:Rfc3339Timestamp;
}
