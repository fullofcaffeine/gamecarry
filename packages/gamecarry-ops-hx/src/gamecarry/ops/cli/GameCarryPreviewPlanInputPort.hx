package gamecarry.ops.cli;

import caf.infra.GameCarryPreviewPipeline;
import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.system.cafops.CafopsPreviewPlanBinding;
import caf.system.cafops.CafopsPreviewPlanCommandDiagnosticCodes.CafopsPreviewCommandPipelineUnavailable;
import caf.system.cafops.CafopsPreviewPlanCommandInput;
import caf.system.cafops.CafopsPreviewPlanInputPort;

/**
	Mounts GameCarry's one CML-authored infrastructure preview pipeline.

	The caller must supply a reviewed, native-free binding. This port does not
	observe a host, discover files, select a latest artifact, or execute a tool.
**/
class GameCarryPreviewPlanInputPort implements CafopsPreviewPlanInputPort {
	final input:CafopsPreviewPlanCommandInput;

	public function new(binding:CafopsPreviewPlanBinding) {
		input = {pipeline: GameCarryPreviewPipeline.pipeline(), binding: binding};
	}

	public function resolve(pipelineId:CafId):Outcome<CafopsPreviewPlanCommandInput, Array<Diagnostic>> {
		if (pipelineId.toString() == input.pipeline.id.toString())
			return Ok(input);
		return Err([
			DiagnosticTools.errorCode(CafopsPreviewCommandPipelineUnavailable,
				"GameCarry has no reviewed Cafops preview input for " + pipelineId.toString())
		]);
	}
}
