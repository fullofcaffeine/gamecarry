package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.ProvenanceRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;

/**
	Product topology authored by GameCarry.

	This record may say that `/download` belongs to the landing deployable. It
	cannot say nginx serves the route, a release exists, or the route is healthy.
**/
typedef GameCarrySystem = {
	final id:CafId;
	final title:String;
	final owner:SourceRef;
	final scope:ScopeRef;
	final provenance:Array<ProvenanceRef>;
	final applications:Array<ApplicationSpec>;
	final publicOriginId:CafId;
	final publicHostname:String;
	final routes:Array<PublicRouteSpec>;
	final authorityBoundary:String;
}
