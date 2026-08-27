package gamecarry.ops.test;

import caf.Workspace;
import caf.apps.GameCarryApps;
import caf.craft.GameCarryDesktopCraft;
import caf.infra.GameCarryOperations;
import caf.infra.GameCarryPreviewPipeline;
import caf.infra.GameCarryProduction;
import caf.graph.GraphProjection;
import caf.modules.CafeteraSources;
import caf.protocol.CafId;
import caf.protocol.CompiledDeclaration;
import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.field;
import caf.system.infra_profile.InfraProfileHeadlessProjection;
import caf.system.infra_profile.InfraProfileModule;
import caf.system.application_contract.ApplicationContractModule;
import caf.system.application_contract.ApplicationContractGraphRefs.applicationConformanceCaseCardNodeId;
import caf.system.application_profile.ApplicationProfileModule;
import caf.system.application_profile.ApplicationProfileGraphRefs.applicationProfileCardNodeId;
import caf.system.craft_framework_profile.CraftFrameworkProfileModule;
import caf.system.craft_framework_profile.CraftFrameworkProfileGraphRefs.craftFrameworkProfileCardNodeId;
import caf.system.cafops.CafopsIntentHeadlessProjection;
import caf.system.cafops.CafopsModule;
import caf.system.cafops.CafopsPlanContract;
import caf.system.cafops.CafopsPreviewSchema;
import caf.system.cafops.CafopsToolsetIntentSchema;
import caf.system.ops_intent.OpsIntentHeadlessProjection;
import caf.system.ops_intent.OpsIntentModule;
import caf.system.tool_plan.ToolPlanHeadlessProjection;
import caf.system.tool_plan.ToolPlanModule;
import caf.system.test_strategy.TestStrategyGraphRefs.laneNodeId;
import caf.system.test_strategy.TestStrategyGraphRefs.coverageNodeId;
import caf.system.test_strategy.TestStrategyModule;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.cml.GameCarryOpsProfileSchema;
import gamecarry.ops.cml.GameCarrySystemSchema;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;

/** Cold deterministic compile proof for the actual GameCarry CML workspace. **/
class SchemaCompileMain {
	static function main():Void {
		final registry = switch SchemaRegistry.create(CafeteraSources.schemaHandlers()) {
			case Ok(value): value;
			case Err(diagnostics): throw "schema registry failed: " + diagnostics.length;
		};
		final artifact = switch GameCarryWorkspaceCompiler.compile(Workspace.document(), registry) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "workspace compile failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
		if (artifact.document.declarations.length != 54) {
			throw "expected eighteen product declarations and thirty-six verification lanes";
		}
		final system = decodeSystem(findDeclaration(artifact.document.declarations, "gamecarry.system"));
		final markupWire = switch GameCarrySystemSchema.encode(GameCarryApps.cml()) {
			case Ok(value): value;
			case Err(diagnostics): throw "markup system did not encode: " + diagnostics.length;
		};
		final referenceWire = switch GameCarrySystemSchema.encode(GameCarryApps.typedReference()) {
			case Ok(value): value;
			case Err(diagnostics): throw "typed reference system did not encode: " + diagnostics.length;
		};
		final markupBytes = switch CanonicalJsonCodec.stringifyDocument(markupWire) {
			case Ok(value): value;
			case Err(diagnostics): throw "markup system did not encode canonically: " + diagnostics.length;
		};
		final referenceBytes = switch CanonicalJsonCodec.stringifyDocument(referenceWire) {
			case Ok(value): value;
			case Err(diagnostics): throw "typed reference did not encode canonically: " + diagnostics.length;
		};
		if (markupBytes != referenceBytes) {
			throw "GameCarry system markup changed the canonical CML bytes";
		}
		if (system.applications.length != 3 || system.routes.length != 2) {
			throw "unexpected application or route count";
		}
		if (system.routes[0].targetDeployableRef.toString() != system.routes[1].targetDeployableRef.toString()) {
			throw "root and download routes must share one deployable";
		}
		for (application in system.applications) {
			if (application.kind != gamecarry.ops.cml.ApplicationKind.StaticWeb && application.deployableRef != null) {
				throw "only the static landing may be a server deployable";
			}
		}

		final profile = switch GameCarryOpsProfileSchema.decode(findDeclaration(artifact.document.declarations, "gamecarry.ops.profile").value) {
			case Ok(value): value;
			case Err(diagnostics): throw "compiled operations profile failed to decode: " + diagnostics.length;
		};
		if (profile.systemRef.toString() != system.id.toString()
			|| profile.deployIntentRefs.length != 1
			|| profile.devboxProfileRefs.length != 1) {
			throw "operations profile does not select the intended declarations";
		}
		final toolset = switch CafopsToolsetIntentSchema.decode(findDeclaration(artifact.document.declarations, "caf.cafops.toolset-intent").value) {
			case Ok(value): value;
			case Err(diagnostics): throw "compiled Cafops toolset failed to decode: " + diagnostics.length;
		};
		final managedReleaseEffect = switch toolset.managedReleaseEffect {
			case null: "";
			case value: value.toString();
		};
		if (toolset.tools.length != 6 || managedReleaseEffect != CafopsPlanContract.ManagedReleaseEffectId) {
			throw "Cafops toolset does not select the intended GameCarry tool authority";
		}
		final preview = switch CafopsPreviewSchema.decode(findDeclaration(artifact.document.declarations, "caf.cafops.preview-pipeline").value) {
			case Ok(value): value;
			case Err(diagnostics): throw "compiled preview pipeline failed to decode: " + diagnostics.length;
		};
		assertPreviewParity(preview);

		final graph = switch GraphProjection.build(artifact, [
			{owner: moduleBuild(ApplicationContractModule.manifest()), projector: ApplicationContractModule.projectorContributions()[0].projector},
			{owner: moduleBuild(ApplicationProfileModule.manifest()), projector: ApplicationProfileModule.projectorContributions()[0].projector},
			{owner: moduleBuild(CraftFrameworkProfileModule.manifest()), projector: CraftFrameworkProfileModule.projectorContributions()[0].projector},
			{owner: moduleBuild(CafopsModule.manifest()), projector: CafopsModule.projectorContributions()[0].projector},
			{owner: moduleBuild(InfraProfileModule.manifest()), projector: InfraProfileModule.projectorContributions()[0].projector},
			{owner: moduleBuild(OpsIntentModule.manifest()), projector: OpsIntentModule.projectorContributions()[0].projector},
			{owner: moduleBuild(ToolPlanModule.manifest()), projector: ToolPlanModule.projectorContributions()[0].projector},
			{owner: moduleBuild(TestStrategyModule.manifest()), projector: TestStrategyModule.projectorContributions()[0].projector}
		]) {
			case Ok(value): value;
			case Err(diagnostics): throw "graph projection failed: " + diagnostics.map(item -> item.code.toString()).join(",");
		};
		for (lane in GameCarryVerification.workspaceLanes()) {
			final expectedNode = laneNodeId(lane.lane).toString();
			if (!hasNode(graph.snapshot.nodes, expectedNode)) {
				throw "verification lane is missing from the derived graph: " + lane.lane.toString();
			}
		}
		for (expectedNode in [
			applicationProfileCardNodeId(cafId("caf:application:profile:gamecarry-desktop")),
			applicationConformanceCaseCardNodeId(cafId(GameCarryDesktopCraft.FirstRunCaseId.toString())),
			applicationConformanceCaseCardNodeId(cafId(GameCarryDesktopCraft.ReturningCaseId.toString())),
			coverageNodeId(cafId("caf:test-coverage:gamecarry:desktop-onboarding")),
			craftFrameworkProfileCardNodeId(cafId("caf:framework:craft:profile:gamecarry-desktop"))
		]) {
			if (!hasNode(graph.snapshot.nodes, expectedNode.toString()))
				throw "desktop Craft declaration is missing from the derived graph: " + expectedNode.toString();
		}
		final project = cafId("caf:gamecarry:project:main");
		final client = cafId("caf:gamecarry:client:cafops-headless");
		final infraHeadless = headlessDigest(InfraProfileHeadlessProjection.build(project, client, artifact), "infra");
		final opsHeadless = headlessDigest(OpsIntentHeadlessProjection.build(project, client, artifact), "ops");
		final toolHeadless = headlessDigest(ToolPlanHeadlessProjection.build(project, client, artifact), "tool");
		final cafopsHeadless = headlessDigest(CafopsIntentHeadlessProjection.build(project, client, artifact), "cafops");
		final summary:WireValue = ObjectValue([
			field("cafopsHeadlessDigest", StringValue(cafopsHeadless)),
			field("compiledDigest", StringValue(artifact.digest.toString())),
			field("declarationCount", NumberValue(Std.string(artifact.document.declarations.length))),
			field("graphDigest", StringValue(graph.digest.toString())),
			field("graphEdgeCount", NumberValue(Std.string(graph.snapshot.edges.length))),
			field("graphNodeCount", NumberValue(Std.string(graph.snapshot.nodes.length))),
			field("infraHeadlessDigest", StringValue(infraHeadless)),
			field("opsHeadlessDigest", StringValue(opsHeadless)),
			field("toolHeadlessDigest", StringValue(toolHeadless))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(json): json;
			case Err(diagnostics): throw "summary encoding failed: " + diagnostics.length;
		});
	}

	static function hasNode(nodes:Array<caf.graph.GraphNode>, expected:String):Bool {
		for (node in nodes) {
			if (node.id.toString() == expected) {
				return true;
			}
		}
		return false;
	}

	static function decodeSystem(declaration:CompiledDeclaration):gamecarry.ops.cml.GameCarrySystem {
		return switch GameCarrySystemSchema.decode(declaration.value) {
			case Ok(value): value;
			case Err(diagnostics): throw "compiled system failed to decode: " + diagnostics.length;
		};
	}

	static function assertPreviewParity(compiled:caf.system.cafops.CafopsPreviewPipeline):Void {
		final markup = canonicalPreview(GameCarryPreviewPipeline.pipeline());
		final reference = canonicalPreview(GameCarryPreviewPipeline.typedReference());
		if (markup != reference) {
			throw "GameCarry preview markup changed the canonical CML bytes";
		}
		if (canonicalPreview(compiled) != markup || compiled.operations.length != 3 || !compiled.stopOnFailure) {
			throw "compiled GameCarry preview pipeline changed its required sequence";
		}
		if (compiled.infraProfileRef.toString() != GameCarryProduction.profileRef().toString()
			|| compiled.providerBindingCandidateRefs.length != 1
			|| compiled.providerBindingCandidateRefs[0].toString() != GameCarryProduction.providerBindingCandidateRef().toString()
			|| compiled.opsIntentRefs.length != 1
			|| compiled.opsIntentRefs[0].toString() != GameCarryOperations.deployIntentRef().toString()) {
			throw "compiled GameCarry preview pipeline changed its infrastructure or operations references";
		}
		final deploy = GameCarryOperations.deployIntent();
		for (operation in compiled.operations) {
			if (!containsId(deploy.toolPlanRefs, operation.toolPlanRef)
				|| !containsId(deploy.adapterAttemptPlanRefs, operation.adapterAttemptPlanRef)) {
				throw "preview operation is not bound to a plan declared by the GameCarry deploy intent: " + operation.id.toString();
			}
		}
	}

	static function containsId(values:Array<CafId>, expected:CafId):Bool {
		for (value in values) {
			if (value.toString() == expected.toString())
				return true;
		}
		return false;
	}

	static function canonicalPreview(value:caf.system.cafops.CafopsPreviewPipeline):String {
		final wire = switch CafopsPreviewSchema.encode(value) {
			case Ok(result): result;
			case Err(diagnostics): throw "preview pipeline did not encode: " + diagnostics.length;
		};
		return switch CanonicalJsonCodec.stringifyDocument(wire) {
			case Ok(result): result;
			case Err(diagnostics): throw "preview pipeline was not canonical: " + diagnostics.length;
		};
	}

	static function findDeclaration(declarations:Array<CompiledDeclaration>, schemaId:String):CompiledDeclaration {
		for (declaration in declarations) {
			if (declaration.schema.id.toString() == schemaId) {
				return declaration;
			}
		}
		throw "missing compiled declaration for " + schemaId;
	}

	static function moduleBuild(manifest:caf.module.ModuleManifest):caf.module.ModuleBuildRef {
		return {id: manifest.id, version: manifest.version};
	}

	static function headlessDigest(outcome:Outcome<caf.system.headless.HeadlessReadModelPacket, Array<caf.protocol.Diagnostic>>, label:String):String {
		return switch outcome {
			case Ok(packet): packet.readModelDigest.toString();
			case Err(diagnostics): throw label + " headless projection failed: " + diagnostics.map(item -> item.code.toString()).join(",");
		};
	}

	static function cafId(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(id): id;
			case Err(_): throw "invalid fixture CafId: " + value;
		}
	}
}
