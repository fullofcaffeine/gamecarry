package gamecarry.ops.plan;

import caf.protocol.Digest;
import haxe.io.Bytes;

/** Canonical bytes and digest for one validated planning value. **/
typedef PlanningArtifact<T> = {
	final value:T;
	final bytes:Bytes;
	final digest:Digest;
}
