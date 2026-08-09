package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ScopeRef;

/** Exact reviewed inputs from which a desired-state plan is derived. **/
typedef DesiredStateInput = {
	final workspaceDigest:Digest;
	final implementationDigest:Digest;
	final target:ScopeRef;
	final subjectRef:CafId;
	final artifactSetDigest:Digest;
	final allowedEffects:Array<EffectRef>;
}
