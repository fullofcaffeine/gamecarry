package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.ProvenanceRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;

/**
	Product-owned selection of reusable Cafetera operations declarations.

	The selected records continue to be owned and validated by their Cafetera
	modules. This profile only explains how GameCarry composes them for one
	environment; it cannot claim provider availability, permission, execution,
	health, rollback, installed tools, observations, or receipts.
**/
typedef GameCarryOpsProfile = {
	final id:CafId;
	final title:String;
	final owner:SourceRef;
	final scope:ScopeRef;
	final provenance:Array<ProvenanceRef>;
	final systemRef:CafId;
	final environmentRef:CafId;
	final infraProfileRefs:Array<CafId>;
	final providerBindingCandidateRefs:Array<CafId>;
	final buildProfileRefs:Array<CafId>;
	final deployIntentRefs:Array<CafId>;
	final healthCheckIntentRefs:Array<CafId>;
	final rollbackIntentRefs:Array<CafId>;
	final devboxProfileRefs:Array<CafId>;
	final effectPolicyRefs:Array<CafId>;
	final authorityBoundary:String;
}
