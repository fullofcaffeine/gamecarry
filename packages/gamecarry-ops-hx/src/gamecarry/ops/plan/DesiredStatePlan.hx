package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ScopeRef;

/**
	Targeted desired state derived from reviewed CML and immutable build inputs.

	This is still a plan. It does not claim that the target was inspected,
	changed, or verified.
**/
typedef DesiredStatePlan = {
	final id:CafId;
	final workspaceDigest:Digest;
	final implementationDigest:Digest;
	final target:ScopeRef;
	/** Reviewed deployable, devbox profile, or other exact planning subject. **/
	final subjectRef:CafId;
	final artifactSetDigest:Digest;
	final allowedEffects:Array<EffectRef>;
}
