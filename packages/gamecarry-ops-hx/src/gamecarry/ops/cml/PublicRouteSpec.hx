package gamecarry.ops.cml;

import caf.protocol.CafId;

/** Maps one public product path to one declared immutable deployable. **/
typedef PublicRouteSpec = {
	final path:String;
	final targetDeployableRef:CafId;
}
