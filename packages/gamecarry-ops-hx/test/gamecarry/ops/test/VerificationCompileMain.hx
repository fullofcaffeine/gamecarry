package gamecarry.ops.test;

import caf.Workspace;
import caf.modules.CafeteraSources;
import caf.protocol.Diagnostic;
import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.field;
import caf.test.TestArtifactContracts;
import caf.test.TestLaneCatalog;
import caf.test.TestLaneCatalogContracts;
import caf.test.TestPlan;
import caf.test.TestResolveService;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;

/** Proves that CML selects the current GameCarry verification topology exactly. **/
class VerificationCompileMain {
	static function main():Void {
		final compiled = require(GameCarryWorkspaceCompiler.compile(Workspace.document(), registry()), "GameCarry workspace compile");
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
		final expected = GameCarryVerification.lanes();
		if (catalog.executed || catalog.lanes.length != expected.length) {
			throw "verification catalog must contain every CML lane without claiming execution";
		}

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

		final catalogArtifact = require(TestLaneCatalogContracts.artifact(catalog), "GameCarry verification catalog artifact");
		final planArtifact = require(TestArtifactContracts.planArtifact(plan), "GameCarry verification plan artifact");
		final planBytes = planArtifact.bytes.toString();
		for (forbidden in ["\"stdout\":", "\"stderr\":", "\"passed\":", "\"receiptStatus\":", "\"exitCode\":"]) {
			if (planBytes.indexOf(forbidden) >= 0) {
				throw "verification plan contains a forbidden native result claim: " + forbidden;
			}
		}
		assertMissingDependencyRejected(catalog);

		final summary:WireValue = ObjectValue([
			field("catalogDigest", StringValue(catalogArtifact.digest.toString())),
			field("checkGateLane", StringValue(GameCarryVerification.CheckGateLane)),
			field("executed", BoolValue(catalog.executed)),
			field("laneCount", NumberValue(Std.string(plan.selectedLanes.length))),
			field("laneOrder", ArrayValue([for (lane in plan.selectedLanes) StringValue(lane.lane)])),
			field("nativeSelections", ArrayValue([for (selection in selections) StringValue(selection)])),
			field("planDigest", StringValue(planArtifact.digest.toString()))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(value): value;
			case Err(diagnostics): throw "verification summary encoding failed: " + diagnosticSummary(diagnostics);
		});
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
			case Ok(_): throw "missing verification dependency must fail closed";
			case Err(_):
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
