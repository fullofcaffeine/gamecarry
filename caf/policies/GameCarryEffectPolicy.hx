package caf.policies;

import caf.GameCarryCmlSupport.id;
import caf.protocol.CafId;

/**
	Product policy identities cited by no-effect CML.

	This is deliberately not an execution grant. GCOPS-6 will bind exact plans,
	targets, effects, actors, and expiry before the Caf effect-policy evaluator is
	allowed to authorize an attempt.
**/
class GameCarryEffectPolicy {
	public static function productionRef():CafId {
		return id("caf:gamecarry:effect-policy:production");
	}

	public static function readOnlyObservationRef():CafId {
		return id("caf:gamecarry:effect-policy:read-only-observation");
	}
}
