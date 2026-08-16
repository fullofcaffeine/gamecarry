package gamecarry.ops.test;

import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import caf.system.cafops.CafopsPreviewReceiptSetValidator;

/** Deterministic GameCarry binding over Caf's generic preview planner. **/
class PreviewCompileMain {
	static function main():Void {
		final plan = PreviewTestSupport.plan();
		if (plan.operationCount() != 3)
			throw "GameCarry preview must contain exactly three ordered Actions";
		final actions = plan.actions();
		final actionIds = [for (action in actions) action.id.toString()];
		if (actionIds[0] == actionIds[1] || actionIds[1] == actionIds[2] || actionIds[0] == actionIds[2])
			throw "each GameCarry preview operation needs a distinct Action identity";
		for (action in actions) {
			if (action.effects.length != 4)
				throw "each preview Action must declare one product effect and three Caf runtime effects";
			final input = requireCanonical(action.input);
			for (forbidden in ["argv", "command", "executable", "workingDirectory", "credential", "secret"])
				if (input.indexOf('"$forbidden"') >= 0) throw "preview Action input leaked a native field: " + forbidden;
		}
		final secondCause = actions[1].causationId;
		final thirdCause = actions[2].causationId;
		if (actions[0].causationId != null
			|| !sameCause(secondCause, actions[0].id)
			|| !sameCause(thirdCause, actions[1].id)) {
			throw "preview Actions lost their authored order";
		}
		final receipts = [for (index in 0...plan.operationCount()) PreviewTestSupport.receipt(plan, index)];
		if (CafopsPreviewReceiptSetValidator.validate(plan, receipts).length != 0)
			throw "complete GameCarry preview receipts did not validate";

		final summary:WireValue = ObjectValue([
			field("actionIds", ArrayValue([for (value in actionIds) StringValue(value)])),
			field("artifactSetDigests", ArrayValue([for (index in 0...plan.operationCount()) StringValue(plan.artifactSetDigestAt(index).toString())])),
			field("pipelineDigest", StringValue(plan.pipelineDigest.toString())),
			field("planDigest", StringValue(plan.planDigest.toString())),
			field("receiptCount", NumberValue(Std.string(receipts.length)))
		]);
		Sys.print(requireCanonical(summary));
	}

	static function requireCanonical(value:WireValue):String {
		return switch CanonicalJsonCodec.stringifyDocument(value) {
			case Ok(text): text;
			case Err(diagnostics): throw "preview summary failed: " + diagnostics.length;
		};
	}

	static function sameCause(value:Null<caf.protocol.CafId>, expected:caf.protocol.CafId):Bool {
		return value == null ? false : value.toString() == expected.toString();
	}
}
