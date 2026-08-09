package gamecarry.ops.generate;

import caf.protocol.AuthorityClass;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.Digest;
import caf.protocol.MediaType;
import caf.protocol.OwnershipTier;
import caf.protocol.ProvenanceRef;
import caf.protocol.SchemaRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;

/**
	Caller-owned identity and policy facts for one generated output.

	The factory computes output bytes, digest, and one-output lineage itself.
**/
typedef GeneratedArtifactSpec = {
	final artifactId:CafId;
	final artifactSchema:SchemaRef;
	final artifactOwnership:OwnershipTier;
	final artifactAuthority:AuthorityClass;
	final artifactSource:SourceRef;
	final artifactMediaType:MediaType;
	final artifactLocator:CafUri;
	final artifactProvenance:Array<ProvenanceRef>;
	final lineageId:CafId;
	final title:String;
	final scope:ScopeRef;
	final purpose:String;
	final generatorRef:CafId;
	final generatorVersionRef:CafId;
	final inputRefs:Array<CafId>;
	final inputDigests:Array<Digest>;
	final inputRoleRefs:Array<CafId>;
	final sourceAuthorityRefs:Array<CafId>;
	final outputMediaTypeRef:CafId;
	final outputRoleRef:CafId;
	final ownershipPolicyRefs:Array<CafId>;
	final materializationPolicyRefs:Array<CafId>;
	final expectedReceiptRefs:Array<CafId>;
	final expectedValidatorRefs:Array<CafId>;
	final readinessLabelRefs:Array<CafId>;
	final authorityBoundary:String;
	final forbiddenClaims:Array<String>;
	final nonGoals:Array<String>;
	final migrationOrDeletionPlan:String;
	final provenance:Array<ProvenanceRef>;
}
