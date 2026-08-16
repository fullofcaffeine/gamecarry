package gamecarry.ops.test;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.EffectReceiptStatus;
import caf.protocol.Outcome;
import caf.protocol.Receipt;
import caf.protocol.ReceiptStatus;
import caf.system.cafops.CafopsPreviewPlan;
import caf.system.cafops.CafopsPreviewPlanBinding;
import caf.system.cafops.CafopsPreviewPlanner;
import gamecarry.ops.generate.AnsibleProjection;
import gamecarry.ops.generate.GeneratedArtifactFactory;
import gamecarry.ops.generate.GeneratedOutput;
import gamecarry.ops.generate.NginxProjection;
import gamecarry.ops.generate.StaticReleaseGenerator;
import gamecarry.ops.generate.StaticRouteProjection;
import gamecarry.ops.test.GenerationTestSupport.entry;
import gamecarry.ops.test.GenerationTestSupport.generatedSpec;
import gamecarry.ops.test.GenerationTestSupport.generatedSpecForBytes;

typedef PreviewGeneratedSet = {
	final release:GeneratedOutput;
	final nginx:GeneratedOutput;
	final ansible:GeneratedOutput;
}

/** Product-level generated inputs, plan binding, and receipts for GCOPS-4B. **/
class PreviewTestSupport {
	public static function generatedSet():PreviewGeneratedSet {
		final release = require(StaticReleaseGenerator.build([
			entry("download/index.html", "<!doctype html><title>Download</title>\n", "text/html"),
			entry("assets/site.css", "body { color: #13211a; }\n", "text/css"),
			entry("index.html", "<!doctype html><title>GameCarry</title>\n", "text/html")
		]), "preview release");
		final routes:Array<StaticRouteProjection> = [
			{publicPath: "/download", releasePath: "download/index.html"},
			{publicPath: "/", releasePath: "index.html"}
		];
		final nginx = require(NginxProjection.build("gamecarry.f12.co", routes), "preview nginx");
		final ansible = AnsibleProjection.build();
		return {
			release: require(GeneratedArtifactFactory.build(
				generatedSpecForBytes("web-landing.zip", release.archiveBytes, "application/zip", "static-release"), release.archiveBytes),
				"preview release artifact"),
			nginx: require(GeneratedArtifactFactory.build(
				generatedSpec("nginx-site.conf.j2", nginx, "text/plain", "nginx-config"), nginx.bytes), "preview nginx artifact"),
			ansible: require(GeneratedArtifactFactory.build(
				generatedSpec("ansible-site.yml", ansible, "application/yaml", "ansible-plan"), ansible.bytes), "preview Ansible artifact")
		};
	}

	public static function binding(set:PreviewGeneratedSet):CafopsPreviewPlanBinding {
		return {
			planRef: PlanningTestSupport.id("caf:gamecarry:plan:local-infrastructure-preview"),
			planDigest: PlanningTestSupport.digest("6"),
			targetFingerprint: PlanningTestSupport.digest("7"),
			operations: [
				{
					operation: PlanningTestSupport.id("caf:gamecarry:cafops-preview:operation:nginx-syntax"),
					artifacts: [{
						role: PlanningTestSupport.id("caf:gamecarry:artifact-role:nginx-config"),
						artifact: set.nginx.artifact.artifact
					}]
				},
				{
					operation: PlanningTestSupport.id("caf:gamecarry:cafops-preview:operation:ansible-syntax"),
					artifacts: [{
						role: PlanningTestSupport.id("caf:gamecarry:artifact-role:ansible-plan"),
						artifact: set.ansible.artifact.artifact
					}]
				},
				{
					operation: PlanningTestSupport.id("caf:gamecarry:cafops-preview:operation:ansible-check-diff"),
					artifacts: [
						{
							role: PlanningTestSupport.id("caf:gamecarry:artifact-role:static-release"),
							artifact: set.release.artifact.artifact
						},
						{
							role: PlanningTestSupport.id("caf:gamecarry:artifact-role:nginx-config"),
							artifact: set.nginx.artifact.artifact
						},
						{
							role: PlanningTestSupport.id("caf:gamecarry:artifact-role:ansible-plan"),
							artifact: set.ansible.artifact.artifact
						}
					]
				}
			]
		};
	}

	public static function plan():CafopsPreviewPlan {
		final set = generatedSet();
		return require(CafopsPreviewPlanner.build(caf.infra.GameCarryPreviewPipeline.pipeline(), binding(set)), "GameCarry preview plan");
	}

	public static function receipt(plan:CafopsPreviewPlan, index:Int):Receipt {
		final action = plan.actionAt(index);
		final artifacts = [for (entry in plan.artifactsAt(index)) entry.artifact];
		return {
			id: PlanningTestSupport.id("caf:gamecarry:receipt:preview-" + index),
			requestId: action.id,
			runId: PlanningTestSupport.id("caf:gamecarry:run:preview-" + index),
			action: action.action,
			status: ReceiptStatus.Succeeded,
			startedAt: PlanningTestSupport.timestamp("2026-08-15T22:00:00Z"),
			finishedAt: PlanningTestSupport.timestamp("2026-08-15T22:00:01Z"),
			output: plan.receiptOutputAt(index),
			artifacts: artifacts,
			effects: [
				for (effectIndex in 0...action.effects.length)
					{
						effect: action.effects[effectIndex],
						status: EffectReceiptStatus.Succeeded,
						artifactIds: effectIndex == 0 ? [for (artifact in artifacts) artifact.id] : [],
						diagnostics: [],
						provenance: [action.requestedBy]
					}
			],
			diagnostics: [],
			provenance: [action.requestedBy]
		};
	}

	public static function require<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(value -> value.code.toString() + ":" + value.message).join("|");
		};
	}
}
