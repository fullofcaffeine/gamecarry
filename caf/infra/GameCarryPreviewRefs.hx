package caf.infra;

import caf.GameCarryCmlSupport.id;
import caf.protocol.CafId;

/** Exact semantic plan references for one product-owned preview operation. */
typedef GameCarryPreviewPlanRefs = {
	final toolPlan:CafId;
	final adapterAttemptPlan:CafId;
}

function nginxSyntaxPreviewRefs():GameCarryPreviewPlanRefs
	return previewRefs("nginx-syntax-preview");

function ansibleSyntaxPreviewRefs():GameCarryPreviewPlanRefs
	return previewRefs("ansible-syntax-preview");

function ansibleChangePreviewRefs():GameCarryPreviewPlanRefs
	return previewRefs("ansible-check-diff-preview");

function previewRefs(name:String):GameCarryPreviewPlanRefs {
	return {
		toolPlan: id("caf:gamecarry:tool-plan:" + name),
		adapterAttemptPlan: id("caf:gamecarry:adapter-attempt-plan:" + name)
	};
}
