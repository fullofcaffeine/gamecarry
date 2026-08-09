package gamecarry.ops.cml;

import caf.protocol.CafId;

/**
	Authored description of one independently runnable GameCarry application.

	A deployable reference says an immutable build may participate in a deploy
	plan. It does not say that the application was built, published, or started.
**/
typedef ApplicationSpec = {
	final id:CafId;
	final sourceRef:CafId;
	final kind:ApplicationKind;
	final buildTaskRef:CafId;
	final artifactRole:ArtifactRole;
	final deployableRef:Null<CafId>;
}
