package gamecarry.ops.test;

import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.action.OpsEvidenceValidator;

/** Deterministic positive proof for admitted actions and terminal evidence. **/
class ActionCompileMain {
	static function main():Void {
		final fixture = ActionTestSupport.fixture();
		final persisted = ActionTestSupport.require(OpsEvidenceValidator.persist(fixture.attempt, fixture.events, fixture.receipt, fixture.artifacts),
			"persisted action evidence");
		ActionTestSupport.require(persisted.replay(), "action evidence replay");
		final summary:WireValue = ObjectValue([
			field("actionId", StringValue(fixture.attempt.action.id.toString())),
			field("actionRef", StringValue(fixture.attempt.action.action.id.toString())),
			field("effectCount", NumberValue(Std.string(fixture.attempt.action.effects.length))),
			field("evidenceDigest", StringValue(persisted.digest.toString())),
			field("idempotencyKey", StringValue(fixture.attempt.action.idempotencyKey.toString())),
			field("recordBytes", NumberValue(Std.string(persisted.recordBytes.length)))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(json): json;
			case Err(diagnostics): throw "action summary failed: " + diagnostics.length;
		});
	}
}
