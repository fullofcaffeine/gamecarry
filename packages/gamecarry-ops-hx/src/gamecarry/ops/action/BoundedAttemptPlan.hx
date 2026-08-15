package gamecarry.ops.action;

import caf.protocol.Action;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ProvenanceRef;
import caf.protocol.WireValue;
import caf.system.effect_policy.EffectPolicyDecision;

/**
	Admitted action plus the exact policy decision that permits an adapter call.

	The object owns defensive copies of mutable arrays and wire trees. Callers
	cannot broaden an admitted effect set by changing an input or getter result.
	This value still does not prove that an adapter ran.
**/
final class BoundedAttemptPlan {
	final ownedAction:Action;
	final ownedEffectPolicyDecision:EffectPolicyDecision;

	public final sourcePlanDigest:Digest;
	public final approvalDigest:Null<Digest>;
	public final requestedBy:ProvenanceRef;
	public var action(get, never):Action;
	public var effectPolicyDecision(get, never):EffectPolicyDecision;

	@:allow(gamecarry.ops.action.GameCarryChangeAttemptPlanner)
	private function new(action:Action, sourcePlanDigest:Digest, approvalDigest:Null<Digest>, requestedBy:ProvenanceRef,
			effectPolicyDecision:EffectPolicyDecision) {
		this.ownedAction = copyAction(action);
		this.sourcePlanDigest = sourcePlanDigest;
		this.approvalDigest = approvalDigest;
		this.requestedBy = copyProvenance(requestedBy);
		this.ownedEffectPolicyDecision = copyDecision(effectPolicyDecision);
	}

	function get_action():Action {
		return copyAction(ownedAction);
	}

	function get_effectPolicyDecision():EffectPolicyDecision {
		return copyDecision(ownedEffectPolicyDecision);
	}

	static function copyAction(value:Action):Action {
		return {
			id: value.id,
			action: {id: value.action.id, version: value.action.version},
			target: copyScope(value.target),
			input: copyWire(value.input),
			idempotencyKey: value.idempotencyKey,
			effects: copyEffects(value.effects),
			requestedBy: copyProvenance(value.requestedBy),
			correlationId: value.correlationId,
			causationId: value.causationId,
			deadline: value.deadline
		};
	}

	static function copyDecision(value:EffectPolicyDecision):EffectPolicyDecision {
		return {
			actionId: value.actionId,
			status: value.status,
			approvedEffects: copyEffects(value.approvedEffects),
			requiredApprovalEffects: copyEffects(value.requiredApprovalEffects),
			satisfierOnlyEffects: copyEffects(value.satisfierOnlyEffects),
			diagnostics: value.diagnostics.copy()
		};
	}

	static function copyEffects(values:Array<EffectRef>):Array<EffectRef> {
		return [for (value in values) {id: value.id, target: copyScope(value.target)}];
	}

	static function copyScope(value:caf.protocol.ScopeRef):caf.protocol.ScopeRef {
		return {kind: value.kind, id: value.id};
	}

	static function copyProvenance(value:ProvenanceRef):ProvenanceRef {
		return {
			source: {uri: value.source.uri, label: value.source.label},
			role: value.role,
			digest: value.digest
		};
	}

	static function copyWire(value:WireValue):WireValue {
		return switch value {
			case NullValue: NullValue;
			case BoolValue(flag): BoolValue(flag);
			case NumberValue(number): NumberValue(number);
			case StringValue(text): StringValue(text);
			case ArrayValue(items): ArrayValue([for (item in items) copyWire(item)]);
			case ObjectValue(fields):
				ObjectValue([for (field in fields) {name: field.name, value: copyWire(field.value)}]);
		};
	}
}
