package gamecarry.ops.test;

import caf.protocol.Receipt;
import caf.system.cafops.CafopsPreviewPlanner;
import caf.system.cafops.CafopsPreviewReceiptSetValidator;

/** Fail-closed product bindings and receipt-set controls for GCOPS-4B. **/
class PreviewNegativeMain {
	static function main():Void {
		var fixtures = 0;
		final pipeline = caf.infra.GameCarryPreviewPipeline.pipeline();
		final binding = PreviewTestSupport.binding(PreviewTestSupport.generatedSet());
		binding.operations[0].artifacts.resize(0);
		expectPlanRejected(pipeline, binding, "missing nginx artifact role");
		fixtures++;

		final plan = PreviewTestSupport.plan();
		final receipts = [for (index in 0...plan.operationCount()) PreviewTestSupport.receipt(plan, index)];
		expectReceiptRejected(plan, receipts.slice(0, 2), "missing terminal receipt");
		fixtures++;
		final reordered = receipts.copy();
		final first = reordered[0];
		reordered[0] = reordered[1];
		reordered[1] = first;
		expectReceiptRejected(plan, reordered, "reordered terminal receipts");
		fixtures++;
		final missingArtifact = receipts.copy();
		missingArtifact[2] = copyReceipt(receipts[2], []);
		expectReceiptRejected(plan, missingArtifact, "missing bound generated artifact");
		fixtures++;
		final mismatchedArtifact = receipts.copy();
		final changedArtifacts = receipts[2].artifacts.copy();
		changedArtifacts[0] = copyArtifact(changedArtifacts[0], PlanningTestSupport.digest("8"));
		mismatchedArtifact[2] = copyReceipt(receipts[2], changedArtifacts);
		expectReceiptRejected(plan, mismatchedArtifact, "changed generated artifact identity");
		fixtures++;

		final staleBinding = PreviewTestSupport.binding(PreviewTestSupport.generatedSet());
		final stalePlan = PreviewTestSupport.require(CafopsPreviewPlanner.build(pipeline, {
			planRef: staleBinding.planRef,
			planDigest: PlanningTestSupport.digest("9"),
			targetFingerprint: staleBinding.targetFingerprint,
			operations: staleBinding.operations
		}), "changed preview plan");
		expectReceiptRejected(stalePlan, receipts, "receipt set from stale plan");
		fixtures++;

		final mismatchedBinding = PreviewTestSupport.binding(PreviewTestSupport.generatedSet());
		mismatchedBinding.operations[0] = {
			operation: PlanningTestSupport.id("caf:gamecarry:cafops-preview:operation:wrong-binding"),
			artifacts: mismatchedBinding.operations[0].artifacts
		};
		expectPlanRejected(pipeline, mismatchedBinding, "operation binding mismatch");
		fixtures++;

		if (CafopsPreviewReceiptSetValidator.validateAttemptAt(plan, 0,
			PlanningTestSupport.id("caf:gamecarry:run:wrong-preview-run"), receipts[0]).length == 0)
			throw "run and receipt mismatch was accepted";
		fixtures++;

		Sys.print('{"previewNegativeFixtures":$fixtures}');
	}

	static function expectPlanRejected(pipeline:caf.system.cafops.CafopsPreviewPipeline,
			binding:caf.system.cafops.CafopsPreviewPlanBinding, label:String):Void {
		switch CafopsPreviewPlanner.build(pipeline, binding) {
			case Ok(_): throw label + " was accepted";
			case Err(diagnostics) if (diagnostics.length > 0):
			case Err(_): throw label + " failed without a diagnostic";
		}
	}

	static function expectReceiptRejected(plan:caf.system.cafops.CafopsPreviewPlan, receipts:Array<Receipt>, label:String):Void {
		if (CafopsPreviewReceiptSetValidator.validate(plan, receipts).length == 0)
			throw label + " was accepted";
	}

	static function copyReceipt(value:Receipt, artifacts:Array<caf.protocol.Artifact>):Receipt {
		return {
			id: value.id,
			requestId: value.requestId,
			runId: value.runId,
			action: value.action,
			status: value.status,
			startedAt: value.startedAt,
			finishedAt: value.finishedAt,
			output: value.output,
			artifacts: artifacts,
			effects: value.effects,
			diagnostics: value.diagnostics,
			provenance: value.provenance
		};
	}

	static function copyArtifact(value:caf.protocol.Artifact, digest:caf.protocol.Digest):caf.protocol.Artifact {
		return {
			id: value.id,
			schema: value.schema,
			ownership: value.ownership,
			authority: value.authority,
			source: value.source,
			mediaType: value.mediaType,
			digest: digest,
			locator: value.locator,
			lineage: value.lineage.copy(),
			provenance: value.provenance.copy()
		};
	}
}
