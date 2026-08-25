package gamecarry.ops.test;

import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import caf.system.cafops.CafopsPreviewReceiptSetValidator;
import caf.system.cafops.CafopsPreviewPlanCommand;
import caf.infra.GameCarryPreviewPipeline;
import gamecarry.ops.cli.GameCarryPreviewPlanInputPort;

/** Deterministic GameCarry binding over Caf's generic preview planner. **/
class PreviewCompileMain {
	static function main():Void {
		final plan = PreviewTestSupport.plan();
		if (plan.operationCount() != 3)
			throw "GameCarry preview must contain exactly three ordered Actions";
		final actions = plan.actions();
		final pipeline = GameCarryPreviewPipeline.pipeline();
		final actionIds = [for (action in actions) action.id.toString()];
		if (actionIds[0] == actionIds[1] || actionIds[1] == actionIds[2] || actionIds[0] == actionIds[2])
			throw "each GameCarry preview operation needs a distinct Action identity";
		for (index in 0...actions.length) {
			final action = actions[index];
			final operation = pipeline.operations[index];
			if (action.effects.length != 4)
				throw "each preview Action must declare one product effect and three Caf runtime effects";
			final input = requireCanonical(action.input);
			for (forbidden in ["argv", "command", "executable", "workingDirectory", "credential", "secret"])
				if (input.indexOf('"$forbidden"') >= 0) throw "preview Action input leaked a native field: " + forbidden;
			for (required in [
				'"adapterAttemptPlanRef":"${operation.adapterAttemptPlanRef.toString()}"',
				'"infraProfileRef":"${pipeline.infraProfileRef.toString()}"',
				'"opsIntentRefs":["${pipeline.opsIntentRefs[0].toString()}"]',
				'"phase":"${operation.phase}"',
				'"providerBindingCandidateRefs":["${pipeline.providerBindingCandidateRefs[0].toString()}"]',
				'"toolPlanRef":"${operation.toolPlanRef.toString()}"'
			])
				if (input.indexOf(required) < 0) throw "preview Action input lost its CML environment binding: " + required;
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

		final command = new CafopsPreviewPlanCommand(new GameCarryPreviewPlanInputPort(PreviewTestSupport.binding(PreviewTestSupport.generatedSet())));
		final commandResponse = command.run([
			"--pipeline",
			"caf:gamecarry:cafops-preview:pipeline:local-infrastructure",
			"--format",
			"json"
		]);
		if (commandResponse.exitCode != 0 || !commandResponse.artifact.result.ok || commandResponse.artifact.result.executed)
			throw "mounted caf ops preview plan did not return a pure planned result";
		final missingResponse = command.run(["--pipeline", "caf:gamecarry:cafops-preview:pipeline:missing"]);
		if (missingResponse.exitCode == 0 || missingResponse.artifact.result.ok || missingResponse.artifact.result.executed)
			throw "an unmounted GameCarry preview pipeline did not fail closed";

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
