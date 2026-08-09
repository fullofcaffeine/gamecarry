package gamecarry.ops.action;

import caf.protocol.Action;
import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.IdempotencyKey;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.action.OpsActionDiagnosticCodes.ActionInvalid;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;
import haxe.crypto.Sha256;

/** Pure lowering from closed semantic fields into a native Caf `Action`. **/
class BoundedActionLowering {
	static inline final InputSchema = "gamecarry.ops.bounded-action-input@1";

	public static function build(spec:BoundedActionSpec):Outcome<Action, Array<Diagnostic>> {
		if (spec.action.version < 1 || spec.effects.length == 0 || spec.target.id == null) {
			return failure("bounded action needs a versioned contract, one exact target, and at least one effect");
		}
		for (effect in spec.effects) {
			if (!sameScope(effect.target, spec.target)) {
				return failure("every bounded action effect must remain inside the exact action target");
			}
		}
		final seed = input(spec);
		final hash = switch caf.protocol.json.CanonicalJsonCodec.stringify(seed) {
			case Ok(value): Sha256.encode("gamecarry.ops.bounded-action.v1\n" + value);
			case Err(diagnostics): return Err(diagnostics);
		};
		final id = switch CafId.create("caf:gamecarry:action-request:" + hash.substr(0, 40)) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final idempotency = switch IdempotencyKey.create("gamecarry.ops." + hash) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		return Ok({
			id: id,
			action: spec.action,
			target: spec.target,
			input: seed,
			idempotencyKey: idempotency,
			effects: copyEffects(spec.effects),
			requestedBy: spec.requestedBy,
			correlationId: spec.correlationId,
			causationId: spec.causationId,
			deadline: spec.deadline
		});
	}

	public static function input(spec:BoundedActionSpec):WireValue {
		return ObjectValue([
			field("action", ObjectValue([
				field("id", StringValue(spec.action.id.toString())),
				field("version", NumberValue(Std.string(spec.action.version)))
			])),
			field("approvalDigest", spec.approvalDigest == null ? NullValue : StringValue(spec.approvalDigest.toString())),
			field("artifactSetDigest", StringValue(spec.artifactSetDigest.toString())),
			field("desiredPlanDigest", StringValue(spec.desiredPlanDigest.toString())),
			field("effects", effectArrayToWire(spec.effects)),
			field("observationDigest", StringValue(spec.observationDigest.toString())),
			field("schema", StringValue(InputSchema)),
			field("sourcePlanDigest", StringValue(spec.sourcePlanDigest.toString())),
			field("target", ProtocolWire.scopeToWire(spec.target))
		]);
	}

	static function copyEffects(values:Array<caf.protocol.EffectRef>):Array<caf.protocol.EffectRef> {
		return [for (value in values) {id: value.id, target: value.target}];
	}

	static function sameScope(left:caf.protocol.ScopeRef, right:caf.protocol.ScopeRef):Bool {
		final leftId = left.id == null ? "" : left.id.toString();
		final rightId = right.id == null ? "" : right.id.toString();
		return left.kind.toString() == right.kind.toString() && leftId == rightId;
	}

	static function failure<T>(message:String):Outcome<T, Array<Diagnostic>> {
		return Err([DiagnosticTools.errorCode(ActionInvalid, message)]);
	}
}
