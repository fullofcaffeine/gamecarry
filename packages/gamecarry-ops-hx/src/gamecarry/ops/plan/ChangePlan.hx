package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;

/**
	Deterministic difference between desired state and one fresh observation.

	`Apply` means only that effects are proposed and approval is required. It is
	not evidence that an adapter ran or that the target is healthy.
**/
typedef ChangePlan = {
	final id:CafId;
	final desiredPlanDigest:Digest;
	final workspaceDigest:Digest;
	final implementationDigest:Digest;
	final target:ScopeRef;
	final targetFingerprint:Digest;
	final observationDigest:Digest;
	final observationEvidenceDigest:Digest;
	final artifactSetDigest:Digest;
	final observedArtifactSetDigest:Null<Digest>;
	final plannedAt:Rfc3339Timestamp;
	final kind:ChangePlanKind;
	final effects:Array<EffectRef>;
	final approvalRequired:Bool;
}
