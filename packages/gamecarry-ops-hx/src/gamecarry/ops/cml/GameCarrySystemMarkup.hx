package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.ProvenanceRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;

/** Typed root value produced by the GameCarry system CML-HX tags. **/
typedef GameCarrySystemMarkup = {
	final id:CafId;
	final title:String;
	final owner:SourceRef;
	final scope:ScopeRef;
	final provenance:Array<ProvenanceRef>;
	final publicOriginId:CafId;
	final publicHostname:String;
	final children:Array<GameCarrySystemMarkupChild>;
}

/** Closed child vocabulary for the GameCarry product-topology declaration. **/
enum GameCarrySystemMarkupChild {
	Application(value:ApplicationSpec);
	Route(value:PublicRouteSpec);
	AuthorityBoundary(value:String);
}
