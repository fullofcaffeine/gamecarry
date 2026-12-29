package gamecarry.ops.test;

import caf.Workspace;
import caf.agents.GameCarryVerificationPolicy;
import caf.craft.GameCarryMobileCraft;
import caf.craft.spec.GameCarryMobileApplicationSpec;
import caf.craft.spec.GameCarryMobileConformanceSpec;
import caf.craft.spec.GameCarryMobileCoverageSpec;
import caf.modules.CafeteraSources;
import caf.protocol.AuthorityClass;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.CompiledDeclaration;
import caf.protocol.Diagnostic;
import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.SourceRef;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.field;
import caf.simulation.GameCarryDeviceJourney;
import caf.simulation.GameCarryPhoneHandoff;
import caf.system.application_contract.ApplicationContractMarkupAuthoring.conformanceCaseFromMarkup;
import caf.system.application_profile.ApplicationProfileMarkupAuthoring.profileFromMarkup;
import caf.system.test_strategy.TestCoverageMarkupAuthoring.testCoverageFromMarkup;
import caf.system.test_strategy.TestCoverageSpec;
import caf.system.headless.HeadlessReadModelCachePolicy;
import caf.system.agentspec.AgentSpecSchema.policyFromWire;
import caf.system.application_target_profile.ApplicationTargetProfileSchema;
import caf.system.simulation.SimulationTopology.SimulationTopologySpec;
import caf.system.simulation.SimulationTopologySchema;
import caf.system.simulation.SimulationWorldSchema;
import caf.system.tool_plan.ToolPlanSchema;
import caf.system.test_strategy.TestStrategyGraphRefs.laneNodeId;
import caf.system.test_strategy.TestLaneKind;
import caf.system.test_strategy.TestStrategyProjection.build;
import caf.test.TestArtifactContracts;
import caf.test.TestLaneCatalog;
import caf.test.TestLaneCatalogContracts;
import caf.test.TestPlan;
import caf.test.TestResolveService;
import caf.test.ResolvedTestLane;
import caf.vfs.VfsMutationRoute;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;
import gamecarry.ops.devbox.AndroidSmokeIntent.androidSmokeIntent;
import gamecarry.ops.devbox.GameCarryDevboxSelections;

/** Proves that CML selects the current GameCarry verification topology exactly. **/
class VerificationCompileMain {
	static function main():Void {
		final compiled = require(GameCarryWorkspaceCompiler.compile(Workspace.document(), registry()), "GameCarry workspace compile");
		assertAgentPolicy(compiled.document.declarations);
		final resolved = TestResolveService.resolve({
			compiledJson: compiled.bytes.toString(),
			compiledDigest: compiled.digest,
			workspaceLockDigest: digest("d"),
			surfaceConfigs: [],
			selection: {
				lanes: [],
				suites: [],
				modules: [],
				profile: null,
				all: true
			}
		});
		if (!resolved.ok || resolved.catalog == null) {
			throw "GameCarry verification catalog failed: " + diagnosticSummary(resolved.diagnostics);
		}
		final catalog:TestLaneCatalog = resolved.catalog;
		final expectedWorkspace = GameCarryVerification.workspaceLanes();
		if (catalog.executed || catalog.lanes.length != expectedWorkspace.length) {
			throw "verification catalog must contain every CML lane without claiming execution";
		}

		final expected = GameCarryVerification.lanes();
		final plan = buildPlan(catalog);
		if (plan.selectedLanes.length != expected.length) {
			throw "aggregate verification plan must select every dependency lane";
		}
		for (index in 0...expected.length) {
			final selected = plan.selectedLanes[index];
			if (selected.lane != expected[index].lane.toString()) {
				throw "verification plan order changed at lane " + Std.string(index);
			}
			if (selected.adapter.supported) {
				throw "CML must not claim that the GameCarry action-backed runner already supports " + selected.lane;
			}
		}
		final selections = GameCarryVerification.nativeSelections();
		for (index in 0...selections.length) {
			if (plan.selectedLanes[index].selection[0] != selections[index]) {
				throw "verification package-script selection changed at lane " + Std.string(index);
			}
		}
		assertSmokeLanes(catalog);

		final catalogArtifact = require(TestLaneCatalogContracts.artifact(catalog), "GameCarry verification catalog artifact");
		final planArtifact = require(TestArtifactContracts.planArtifact(plan), "GameCarry verification plan artifact");
		final projection = require(build(projectId(), clientId(), projectionSource(), compiled, catalogArtifact, planArtifact),
			"GameCarry verification client projection");
		assertProjectionMatchesPlan(projection, plan);
		final planBytes = planArtifact.bytes.toString();
		for (forbidden in [
			"\"stdout\":",
			"\"stderr\":",
			"\"passed\":",
			"\"receiptStatus\":",
			"\"exitCode\":"
		]) {
			if (planBytes.indexOf(forbidden) >= 0) {
				throw "verification plan contains a forbidden native result claim: " + forbidden;
			}
		}
		assertMissingDependencyRejected(catalog);

		assertPlannedMobileCases();

		final summary:WireValue = ObjectValue([
			field("androidRefs", androidRefs(compiled.document.declarations)),
			field("catalogDigest", StringValue(catalogArtifact.digest.toString())),
			field("checkGateLane", StringValue(GameCarryVerification.CheckGateLane)),
			field("executed", BoolValue(catalog.executed)),
			field("journeyPlaces", ArrayValue([for (place in journeyPlaces(compiled.document.declarations)) StringValue(place)])),
			field("laneCount", NumberValue(Std.string(plan.selectedLanes.length))),
			field("laneOrder", ArrayValue([for (lane in plan.selectedLanes) StringValue(lane.lane)])),
			field("nativeSelections", ArrayValue([for (selection in selections) StringValue(selection)])),
			field("otherNativeSelections", ArrayValue([
				for (lane in catalog.lanes)
					if (selections.indexOf(lane.selection[0]) < 0) StringValue(lane.selection[0])
			])),
			field("planDigest", StringValue(planArtifact.digest.toString())),
			field("projectionHeadlessDigest", StringValue(projection.headlessReadModel.readModelDigest.toString())),
			field("projectionResourceManifestDigest", StringValue(projection.resourceManifest.digest.toString())),
			field("projectionSearchDigest", StringValue(projection.searchArtifact.digest.toString())),
			field("smokeLaneOrder", ArrayValue([
				for (lane in GameCarryVerification.smokeLanes())
					StringValue(lane.lane.toString())
			])),
			field("smokeNativeSelections", ArrayValue([
				for (selection in GameCarryVerification.smokeNativeSelections())
					StringValue(selection)
			]))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(value): value;
			case Err(diagnostics): throw "verification summary encoding failed: " + diagnosticSummary(diagnostics);
		});
	}

	/**
		Returns the devices and the transfer place of the device journey. Members
		that run on a device are programs.
	**/
	static function journeyPlaces(declarations:Array<CompiledDeclaration>):Array<String>
		return [
			for (member in topology(declarations, GameCarryDeviceJourney.TopologyId).members)
				if (member.hostMemberId == null) member.title
		];

	/**
		Compare each owner independently. Combining the references could hide
		a missing devbox image behind the phone's image, or a missing package
		behind the application's target.
	**/
	static function androidRefs(declarations:Array<CompiledDeclaration>):WireValue {
		final application = [];
		final phone = [];
		final intent = androidSmokeIntent(declarations);
		final tools = [for (tool in intent.toolFamilyRefs) tool.toString()];
		final runtimes = [];
		final targetRefs = [];
		for (member in topology(declarations, GameCarryPhoneHandoff.TopologyId).members) {
			switch member.id {
				case "phone": for (ref in member.extensionRefs) phone.push(ref.toString());
				case "phone-gamecarry":
					if (member.hostMemberId != "phone" || member.subjectRef?.toString() != GameCarryMobileCraft.ApplicationId.toString())
						throw "the mobile application must run on the declared phone";
					for (ref in member.extensionRefs) application.push(ref.toString());
				default:
			}
		}
		for (item in declarations) {
			if (item.id.toString() == GameCarryMobileCraft.TargetId) {
				final target = require(ApplicationTargetProfileSchema.decodeProfile(item.value), "Android target");
				for (ref in target.mobileExpectationRefs)
					targetRefs.push(ref.toString());
				targetRefs.push(target.adapterFamilyId.toString() + ":" + target.adapterFamilyVersion);
			}
			if (item.id.toString() == GameCarryDevboxSelections.androidSmokeProfileRef().toString())
				for (ref in require(ToolPlanSchema.decodeDevboxProfile(item.value), "Android profile").expectedRuntimeFamilyRefs)
					runtimes.push(ref.toString());
		}
		for (missing in [intent.laneRef, GameCarryDevboxSelections.androidSmokeProfileRef()]) {
			final accepted = try {
				androidSmokeIntent([for (item in declarations) if (item.id.toString() != missing.toString()) item]);
				true;
			} catch (_:String) false;
			if (accepted)
				throw "Android smoke intent survived a missing declaration: " + missing.toString();
		}
		function sorted(names:Array<String>):WireValue {
			names.sort((a, b) -> a == b ? 0 : a < b ? -1 : 1);
			return ArrayValue([for (name in names) StringValue(name)]);
		}
		return ObjectValue([
			field("application", sorted(application)),
			field("devbox", ArrayValue([for (tool in tools) StringValue(tool)])),
			field("phone", sorted(phone)),
			field("runtimes", sorted(runtimes)),
			field("target", sorted(targetRefs))
		]);
	}

	/** The workspace compiler does not report a topology without its world, so this function does. **/
	static function topology(declarations:Array<CompiledDeclaration>, id:String):SimulationTopologySpec {
		final worldRef = SimulationWorldSchema.ref().id.toString();
		final topologyRef = SimulationTopologySchema.ref().id.toString();
		final worlds = [for (item in declarations) if (item.schema.id.toString() == worldRef) item.id.toString()];
		final topologies = [for (item in declarations) if (item.schema.id.toString() == topologyRef && item.id.toString() == id)
			require(SimulationTopologySchema.decode(item.value), id)];
		if (topologies.length != 1 || worlds.indexOf(topologies[0].worldRef.toString()) < 0)
			throw "a topology needs its world: " + id;
		return topologies[0];
	}

	/** A planned journey that a lane covers, or a finished one without a lane, must fail. **/
	static function assertPlannedMobileCases():Void {
		final application = require(profileFromMarkup(GameCarryMobileApplicationSpec.markup()), "mobile profile");
		final cases = [for (markup in GameCarryMobileConformanceSpec.cases()) require(conformanceCaseFromMarkup(markup), "mobile case")];
		final coverage = require(testCoverageFromMarkup(GameCarryMobileCoverageSpec.markup()), "mobile coverage");
		GameCarryMobileCraft.validateLinks(application, cases, coverage);
		function reject(lane:CafId, refs:Array<CafId>):Void {
			final changed:TestCoverageSpec = {id: coverage.id, laneRef: lane, coveredRefs: refs, provenance: coverage.provenance};
			final accepted = try {
				GameCarryMobileCraft.validateLinks(application, cases, changed);
				true;
			} catch (_:String) false;
			if (accepted)
				throw "accepted invalid Android coverage for " + lane.toString() + " with " + refs.join(",");
		}
		reject(coverage.laneRef, cases.map(item -> item.id));
		reject(coverage.laneRef, []);
		reject(cafId(GameCarryVerification.DesktopSmokeLane), coverage.coveredRefs);
		reject(coverage.laneRef, coverage.coveredRefs.concat([cafId("caf:application:conformance-case:unrelated")]));
		reject(coverage.laneRef, coverage.coveredRefs.concat(coverage.coveredRefs));
	}

	static function assertSmokeLanes(catalog:TestLaneCatalog):Void {
		final expected = GameCarryVerification.smokeLanes();
		for (smoke in expected) {
			final matched = findLane(catalog, smoke.lane.toString());
			if (matched.laneKind != TestLaneKind.Smoke
				|| matched.adapter.supported
				|| matched.dependencyLaneRefs.length != 0
				|| matched.selection.length != 1
				|| matched.selection[0] != smoke.selection[0]) {
				throw "smoke lane changed its typed kind, native selection, or unsupported authority boundary: " + smoke.lane.toString();
			}
			final hasNetwork = matched.expectedEffects.indexOf("caf.effect.network.egress") >= 0;
			final needsNetwork = matched.lane == GameCarryVerification.AndroidSmokeLane.toString();
			if (hasNetwork != needsNetwork) {
				throw "only the Android smoke lane can request network access for cold Gradle dependency resolution: " + matched.lane;
			}
		}
	}

	static function findLane(catalog:TestLaneCatalog, expected:String):ResolvedTestLane {
		for (lane in catalog.lanes) {
			if (lane.lane == expected)
				return lane;
		}
		throw "verification catalog is missing smoke lane " + expected;
	}

	static function assertProjectionMatchesPlan(projection:caf.system.test_strategy.TestStrategyProjectionResult, plan:TestPlan):Void {
		if (projection.searchLabels.length != plan.selectedLanes.length) {
			throw "verification client projection must contain every selected lane";
		}
		for (index in 0...plan.selectedLanes.length) {
			final lane = plan.selectedLanes[index];
			final label = projection.searchLabels[index];
			if (label.lane.toString() != lane.lane || label.planOrder != index) {
				throw "verification client projection order changed at lane " + Std.string(index);
			}
			if (label.graphNodeRef.toString() != laneNodeId(cafId(lane.lane)).toString()) {
				throw "verification client projection graph identity changed for " + lane.lane;
			}
			if (!querySelects(projection.headlessQuery.selections, label.graphNodeRef)) {
				throw "verification headless query does not select " + label.graphNodeRef.toString();
			}
		}
		if (projection.resourceManifest.manifest.resources.length != 4) {
			throw "verification VFS projection must contain four exact artifact descriptors";
		}
		for (resource in projection.resourceManifest.manifest.resources) {
			if (resource.authority != AuthorityClass.Derived || resource.mutationRoute != VfsMutationRoute.None) {
				throw "verification VFS projection must stay derived, portable, and mutation-free";
			}
		}
		if (projection.headlessReadModel.cachePolicy != HeadlessReadModelCachePolicy.Rebuildable) {
			throw "verification headless read model must remain rebuildable";
		}
		for (surface in projection.headlessQuery.exposedGraphQueries) {
			if (surface == caf.graph.GraphIndexQuerySurface.SearchLabels) {
				throw "verification headless query must not advertise an unproved SearchLabels backend";
			}
		}
		final searchBytes = projection.searchArtifact.bytes.toString();
		for (forbidden in [
			"\"stdout\":",
			"\"stderr\":",
			"\"passed\":",
			"\"receiptStatus\":",
			"\"exitCode\":"
		]) {
			if (searchBytes.indexOf(forbidden) >= 0) {
				throw "verification search projection contains a forbidden native result claim: " + forbidden;
			}
		}
	}

	static function querySelects(values:Array<caf.system.headless.HeadlessQuerySelection>, expected:CafId):Bool {
		for (value in values) {
			if (value.ref.toString() == expected.toString()) {
				return true;
			}
		}
		return false;
	}

	static function buildPlan(catalog:TestLaneCatalog):TestPlan {
		return require(TestArtifactContracts.buildPlan(catalog, {
			lanes: [GameCarryVerification.CheckGateLane],
			suites: [],
			modules: [],
			tags: [],
			all: false,
			withDeps: true
		}), "GameCarry aggregate verification plan");
	}

	static function assertMissingDependencyRejected(catalog:TestLaneCatalog):Void {
		final missing:TestLaneCatalog = {
			schema: catalog.schema,
			version: catalog.version,
			sourceCompiledDigest: catalog.sourceCompiledDigest,
			workspaceLockDigest: catalog.workspaceLockDigest,
			executed: catalog.executed,
			lanes: catalog.lanes.slice(1)
		};
		switch TestArtifactContracts.buildPlan(missing, {
			lanes: [GameCarryVerification.CheckGateLane],
			suites: [],
			modules: [],
			tags: [],
			all: false,
			withDeps: true
		}) {
			case Ok(_):
				throw "missing verification dependency must fail closed";
			case Err(_):
		}
	}

	static function assertAgentPolicy(declarations:Array<CompiledDeclaration>):Void {
		var matched:Null<CompiledDeclaration> = null;
		for (declaration in declarations) {
			if (declaration.schema.id.toString() == "caf.agentspec.policy") {
				if (matched != null)
					throw "GameCarry workspace must contain one verification AgentSpec policy";
				matched = declaration;
			}
		}
		if (matched == null)
			throw "GameCarry workspace is missing its verification AgentSpec policy";
		final policy = require(policyFromWire(matched.value), "GameCarry verification AgentSpec policy");
		if (policy.id.toString() != GameCarryVerificationPolicy.PolicyId || policy.rules.length != 1) {
			throw "GameCarry verification AgentSpec policy identity or rule count changed";
		}
		final instruction = policy.rules[0].instruction;
		if (instruction.indexOf(GameCarryVerification.CheckGateLane) < 0
			|| instruction.indexOf(GameCarryVerification.ChecksumsLane) >= 0) {
			throw "AgentSpec must select only the aggregate verification lane instead of copying topology";
		}
	}

	static function registry():SchemaRegistry {
		return require(SchemaRegistry.create(CafeteraSources.schemaHandlers()), "GameCarry schema registry");
	}

	static function digest(character:String):Digest {
		return switch Digest.create("sha256:" + [for (_ in 0...64) character].join("")) {
			case Ok(value): value;
			case Err(_): throw "invalid verification fixture digest";
		};
	}

	static function projectId():CafId {
		return cafId("caf:gamecarry:project:main");
	}

	static function clientId():CafId {
		return cafId("caf:headless:client:gamecarry-verification");
	}

	static function projectionSource():SourceRef {
		return {
			uri: cafUri("caf://project/caf:gamecarry:project:main/semantic/test-strategy/projection"),
			label: "GameCarry verification client projection"
		};
	}

	static function cafId(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid verification CafId: " + value;
		};
	}

	static function cafUri(value:String):CafUri {
		return switch CafUri.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid verification CafUri: " + value;
		};
	}

	static function require<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnosticSummary(diagnostics);
		};
	}

	static function diagnosticSummary(diagnostics:Array<Diagnostic>):String {
		return diagnostics.map(diagnostic -> diagnostic.code.toString() + ":" + diagnostic.message).join("|");
	}
}
