package gamecarry.ops.action;

import caf.protocol.CafId;
import caf.protocol.EffectId;
import caf.protocol.EffectRef;
import caf.system.effect_policy.EffectPolicyApproval;
import caf.system.effect_policy.EffectPolicyRisk;
import caf.system.effect_policy.EffectPolicyRule;
import caf.system.cafops.CafopsPlanContract;
import gamecarry.ops.plan.PlanBoundApproval;

/** Product policy classification supplied to Cafetera's pure evaluator. **/
class GameCarryEffectPolicy {
	/** Returns the product read-only effect used by generated-input previews. **/
	public static function previewObservationEffectId():EffectId {
		return switch EffectId.create("caf.effect.gamecarry.preview.observe") {
			case Ok(value): value;
			case Err(_): throw "invalid GameCarry preview effect ID";
		};
	}

	public static function rules(effects:Array<EffectRef>):Array<EffectPolicyRule> {
		final values:Array<EffectPolicyRule> = [];
		for (effect in effects) {
			appendRule(effect, values);
		}
		return values;
	}

	public static function approvals(value:PlanBoundApproval):Array<EffectPolicyApproval> {
		return [
			for (effect in value.effects)
				{
					id: approvalId(value.id, effect),
					effectId: effect.id,
					target: effect.target,
					approvedBy: value.approvedBy,
					reason: "exact GameCarry change-plan approval"
				}
		];
	}

	static function appendRule(effect:EffectRef, values:Array<EffectPolicyRule>):Void {
		final risk:EffectPolicyRisk = switch effect.id.toString() {
			case "caf.effect.gamecarry.preview.observe" | "caf.effect.gamecarry.target.observe":
				EffectPolicyRisk.ReadOnly;
			case CafopsPlanContract.ManagedReleaseEffectId:
				EffectPolicyRisk.LocalWrite;
			case "caf.effect.gamecarry.static-release.write" | "caf.effect.gamecarry.nginx-config.write":
				EffectPolicyRisk.Publication;
			case _:
				return;
		};
		values.push({effectId: effect.id, risk: risk, approvalRequired: risk != EffectPolicyRisk.ReadOnly});
	}

	static function approvalId(approval:CafId, effect:EffectRef):CafId {
		final suffix = haxe.crypto.Sha256.encode(approval.toString() + "\n" + effect.id.toString() + "\n" + scopeKey(effect.target)).substr(0, 32);
		return switch CafId.create("caf:gamecarry:effect-approval:" + suffix) {
			case Ok(value): value;
			case Err(_): throw "invalid derived effect approval ID";
		};
	}

	static function scopeKey(value:caf.protocol.ScopeRef):String {
		return value.kind.toString() + ":" + (value.id == null ? "" : value.id.toString());
	}
}
