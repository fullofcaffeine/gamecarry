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

	Version 2 selects the system, the environment, the devbox profile, and the
	effect policy. Version 1 also selected infra-profile, provider-binding,
	build, deploy, health-check, and rollback declarations. Cafetera removed
	those schemas, so the fields were removed here.
**/
typedef GameCarryOpsProfile = {
	final id:CafId;
	final title:String;
	final owner:SourceRef;
	final scope:ScopeRef;
	final provenance:Array<ProvenanceRef>;
	final systemRef:CafId;
	final environmentRef:CafId;
	final devboxProfileRefs:Array<CafId>;
	final effectPolicyRefs:Array<CafId>;
	final authorityBoundary:String;
}
