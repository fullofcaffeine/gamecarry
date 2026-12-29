package gamecarry.ops.cli.devbox;

import caf.Workspace;
import caf.modules.CafeteraSources;
import caf.protocol.CompiledDocumentArtifact;
import caf.protocol.Digest;
import caf.protocol.EffectId;
import caf.protocol.EffectRef;
import caf.protocol.Outcome;
import caf.schema.SchemaRegistry;
import caf.system.cafops.CafopsPlanContract;
import gamecarry.ops.cli.BuildProvenance;
import gamecarry.ops.cli.devbox.DevboxTargetBinding.DevboxBinding;
import gamecarry.ops.cli.devbox.DevboxTargetBinding.DevboxBindingResult;
import gamecarry.ops.cli.native.ProjectLayout.ProjectLayoutPaths;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;
import gamecarry.ops.devbox.DevboxConvergencePlanner;
import gamecarry.ops.devbox.AndroidSmokeIntent;
import gamecarry.ops.devbox.AndroidSmokeIntent.androidSmokeIntent;
import gamecarry.ops.devbox.DevboxEvaluation;
import gamecarry.ops.devbox.DevboxInspection;
import gamecarry.ops.devbox.DevboxPlanDecision;
import gamecarry.ops.devbox.DevboxToolset;
import gamecarry.ops.devbox.GameCarryDevboxSelections;
import gamecarry.ops.plan.ChangePlan;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlan;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.plan.PlanningArtifact;

typedef DevboxRun = {
	final binding:DevboxBinding;
	final workspaceDigest:Digest;
	final androidSmokeIntent:AndroidSmokeIntent;
	final implementationDigest:Digest;
	final toolset:PlanningArtifact<DevboxToolset>;
	final inspection:PlanningArtifact<DevboxInspection>;
	final evaluation:DevboxEvaluation;
	final desired:PlanningArtifact<DesiredStatePlan>;
	final change:Null<PlanningArtifact<ChangePlan>>;
}

/** Composes CML, native evidence, and pure planning without attempting effects. **/
class DevboxService {
	public static function setup(layout:ProjectLayoutPaths):DevboxBindingResult {
		return DevboxTargetBinding.setup(layout.bindingPath);
	}

	public static function plan(layout:ProjectLayoutPaths):DevboxRun {
		final platform = normalizePlatform(js.Node.process.platform);
		final architecture = normalizeArchitecture(js.Node.process.arch);
		final binding = DevboxTargetBinding.load(layout.bindingPath);
		final locks = RepositoryLocks.read(layout.projectRoot, platform, architecture);
		final toolset = require(GameCarryDevboxSelections.build(locks.selections), "desired devbox toolset failed validation");
		final inspection = DevboxNativeInspector.inspect(binding, locks, toolset);
		final evaluation = require(DevboxConvergencePlanner.evaluate(toolset, inspection), "devbox inspection did not match its desired toolset");
		final workspace = compileWorkspace();
		final workspaceDigest = workspace.digest;
		final implementationDigest = digest(BuildProvenance.current().implementationDigest);
		final target = DevboxTargetBinding.scope(binding);
		final desired = require(DesiredStatePlanner.build({
			workspaceDigest: workspaceDigest,
			implementationDigest: implementationDigest,
			target: target,
			subjectRef: GameCarryDevboxSelections.profileRef(),
			artifactSetDigest: toolset.digest,
			allowedEffects: [devboxEffect(target)]
		}), "devbox desired-state plan failed validation");
		final change = switch evaluation.decision {
			case Blocked: null;
			case NoChange | Apply:
				require(ChangePlanner.build(desired, evaluation.targetObservation, inspection.value.observedAt), "devbox change plan failed validation");
		};
		return {
			binding: binding,
			androidSmokeIntent: androidSmokeIntent(workspace.document.declarations),
			workspaceDigest: workspaceDigest,
			implementationDigest: implementationDigest,
			toolset: toolset,
			inspection: inspection,
			evaluation: evaluation,
			desired: desired,
			change: change
		};
	}

	static function compileWorkspace():CompiledDocumentArtifact {
		final registry = require(SchemaRegistry.create(CafeteraSources.schemaHandlers()), "GameCarry CML schema registry failed");
		return require(GameCarryWorkspaceCompiler.compile(Workspace.document(), registry), "GameCarry CML workspace failed validation");
	}

	static function devboxEffect(target:caf.protocol.ScopeRef):EffectRef {
		return {
			id: switch EffectId.create(CafopsPlanContract.ManagedReleaseEffectId) {
				case Ok(value): value;
				case Err(_): throw "GameCarry devbox effect ID is invalid";
			},
			target: target
		};
	}

	static function normalizePlatform(value:String):String {
		return switch value {
			case "darwin" | "linux": value;
			case _: throw "this operating system is not supported by GameCarry devbox convergence";
		}
	}

	static function normalizeArchitecture(value:String):String {
		return switch value {
			case "arm64" | "x64": value;
			case _: throw "this CPU architecture is not supported by GameCarry devbox convergence";
		}
	}

	static function digest(value:String):Digest {
		return switch Digest.create(value) {
			case Ok(result): result;
			case Err(_): throw "embedded implementation digest is invalid";
		}
	}

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, message:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(_): throw message;
		}
	}
}
