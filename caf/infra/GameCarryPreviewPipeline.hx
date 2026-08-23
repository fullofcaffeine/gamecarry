package caf.infra;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.GameCarryCmlSupport;
import caf.protocol.ActionId;
import caf.protocol.ActionRef;
import caf.protocol.EffectId;
import caf.protocol.ScopeRefs;
import caf.system.cafops.CafopsPreviewHxxAuthoring.*;
import caf.system.cafops.CafopsPreviewMarkup;
import caf.system.cafops.CafopsPreviewMarkupAuthoring.pipelineFromMarkup;
import caf.system.cafops.CafopsPreviewOperationKind;
import caf.system.cafops.CafopsPreviewPhase;
import caf.system.cafops.CafopsPreviewPipeline;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds;
import caf.infra.GameCarryPreviewRefs.GameCarryPreviewPlanRefs;
import caf.infra.GameCarryPreviewRefs.ansibleChangePreviewRefs;
import caf.infra.GameCarryPreviewRefs.ansibleSyntaxPreviewRefs;
import caf.infra.GameCarryPreviewRefs.nginxSyntaxPreviewRefs;
import gamecarry.ops.action.GameCarryEffectPolicy;

/**
	Defines GameCarry's ordered local infrastructure previews in generic Caf CML.

	This declaration owns stable operation and evidence requirements. Product
	adapters still own nginx, Ansible, native paths, arguments, and observations.
	Each configure-phase check cites its own semantic tool and adapter plan. These
	references do not contain a command, path, live observation, or success claim.
**/
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
@:jsx_no_inline_markup
class GameCarryPreviewPipeline {
	public static inline final SourceUri = "caf://project/gamecarry/source/caf/infra/GameCarryPreviewPipeline.hx";
	static final RuntimeEffects = [
		GameCarryEffectPolicy.previewObservationEffectId().toString(),
		ProcessAdapterRuntimeEffectIds.processSpawn().toString(),
		ProcessAdapterRuntimeEffectIds.fileRead().toString(),
		ProcessAdapterRuntimeEffectIds.lifecycleWrite().toString()
	].join(",");

	/** Returns the readable CML-HX source before schema lowering. **/
	public static function markup():CafopsPreviewMarkup {
		return <previewPipeline id="caf:gamecarry:cafops-preview:pipeline:local-infrastructure" title="GameCarry local infrastructure preview">
			<owner>GameCarry operations</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Validate generated nginx and Ansible inputs on a local disposable target before any deployment approval.</purpose>
			<target kind="caf.scope.host" id="caf:gamecarry:target:local-preview" />
			<infraProfileRef ref={GameCarryProduction.profileRef().toString()} />
			<providerBindingCandidate ref={GameCarryProduction.providerBindingCandidateRef().toString()} />
			<opsIntent ref={GameCarryOperations.deployIntentRef().toString()} />
			<operation id="caf:gamecarry:cafops-preview:operation:nginx-syntax" phase={CafopsPreviewPhase.Configure} kind={CafopsPreviewOperationKind.ConfigurationSyntax} toolPlanRef={nginxSyntaxPreviewRefs().toolPlan.toString()} adapterAttemptPlanRef={nginxSyntaxPreviewRefs().adapterAttemptPlan.toString()} action="caf.action.gamecarry.preview-nginx-configuration" actionVersion={1} artifactRoles="caf:gamecarry:artifact-role:nginx-config" effects={RuntimeEffects} receiptExpectationRef="caf:gamecarry:receipt-expectation:nginx-syntax-preview" />
			<operation id="caf:gamecarry:cafops-preview:operation:ansible-syntax" phase={CafopsPreviewPhase.Configure} kind={CafopsPreviewOperationKind.AutomationSyntax} toolPlanRef={ansibleSyntaxPreviewRefs().toolPlan.toString()} adapterAttemptPlanRef={ansibleSyntaxPreviewRefs().adapterAttemptPlan.toString()} action="caf.action.gamecarry.preview-ansible-syntax" actionVersion={1} artifactRoles="caf:gamecarry:artifact-role:ansible-plan" effects={RuntimeEffects} receiptExpectationRef="caf:gamecarry:receipt-expectation:ansible-syntax-preview" />
			<operation id="caf:gamecarry:cafops-preview:operation:ansible-check-diff" phase={CafopsPreviewPhase.Configure} kind={CafopsPreviewOperationKind.ChangePreview} toolPlanRef={ansibleChangePreviewRefs().toolPlan.toString()} adapterAttemptPlanRef={ansibleChangePreviewRefs().adapterAttemptPlan.toString()} action="caf.action.gamecarry.preview-ansible-change" actionVersion={1} artifactRoles="caf:gamecarry:artifact-role:static-release,caf:gamecarry:artifact-role:nginx-config,caf:gamecarry:artifact-role:ansible-plan" effects={RuntimeEffects} receiptExpectationRef="caf:gamecarry:receipt-expectation:ansible-check-diff-preview" />
			<stopOnFailure value={true} />
			<authorityBoundary>GameCarry preview order and evidence expectations only. Caf owns the generic planner and runner. Product adapters own tools, paths, arguments, observations, publication, and receipts.</authorityBoundary>
			<nonGoal>No production target, deployment approval, executable path, argument, working directory, provider, credential, observed result, or health claim.</nonGoal>
			<nonGoal>No generated artifact, process result, or receipt exists because this declaration compiles.</nonGoal>
			<provenance label="GameCarry infrastructure preview CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</previewPipeline>;
	}

	/** Returns the schema-validated preview intent used by pure planning. **/
	public static function pipeline():CafopsPreviewPipeline {
		return switch pipelineFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics): throw "GameCarry preview CML failed: "
					+ diagnostics.map(value -> value.code.toString() + ":" + value.message).join("|");
		};
	}

	/**
		Returns an independently authored typed reference for parity tests.

		If inline markup lowers a field differently, canonical schema bytes differ.
	**/
	public static function typedReference():CafopsPreviewPipeline {
		final ownerSource = source("GameCarry infrastructure preview CML", SourceUri);
		final effects = runtimeEffects();
		return {
			id: id("caf:gamecarry:cafops-preview:pipeline:local-infrastructure"),
			title: "GameCarry local infrastructure preview",
			owner: "GameCarry operations",
			scope: projectScope(),
			purpose: "Validate generated nginx and Ansible inputs on a local disposable target before any deployment approval.",
			target: ScopeRefs.withId("caf.scope.host", id("caf:gamecarry:target:local-preview")),
			infraProfileRef: GameCarryProduction.profileRef(),
			providerBindingCandidateRefs: [GameCarryProduction.providerBindingCandidateRef()],
			opsIntentRefs: [GameCarryOperations.deployIntentRef()],
			operations: [
				typedOperation("caf:gamecarry:cafops-preview:operation:nginx-syntax", CafopsPreviewOperationKind.ConfigurationSyntax,
					nginxSyntaxPreviewRefs(),
					"caf.action.gamecarry.preview-nginx-configuration", ["caf:gamecarry:artifact-role:nginx-config"], effects,
					"caf:gamecarry:receipt-expectation:nginx-syntax-preview"),
				typedOperation("caf:gamecarry:cafops-preview:operation:ansible-syntax", CafopsPreviewOperationKind.AutomationSyntax,
					ansibleSyntaxPreviewRefs(),
					"caf.action.gamecarry.preview-ansible-syntax", ["caf:gamecarry:artifact-role:ansible-plan"], effects,
					"caf:gamecarry:receipt-expectation:ansible-syntax-preview"),
				typedOperation("caf:gamecarry:cafops-preview:operation:ansible-check-diff", CafopsPreviewOperationKind.ChangePreview,
					ansibleChangePreviewRefs(),
					"caf.action.gamecarry.preview-ansible-change", [
						"caf:gamecarry:artifact-role:static-release",
						"caf:gamecarry:artifact-role:nginx-config",
						"caf:gamecarry:artifact-role:ansible-plan"
					], effects, "caf:gamecarry:receipt-expectation:ansible-check-diff-preview")
			],
			stopOnFailure: true,
			authorityBoundary: "GameCarry preview order and evidence expectations only. Caf owns the generic planner and runner. Product adapters own tools, paths, arguments, observations, publication, and receipts.",
			nonGoals: [
				"No production target, deployment approval, executable path, argument, working directory, provider, credential, observed result, or health claim.",
				"No generated artifact, process result, or receipt exists because this declaration compiles."
			],
			provenance: GameCarryCmlSupport.provenance(ownerSource)
		};
	}

	static function typedOperation(operationId:String, kind:CafopsPreviewOperationKind, planRefs:GameCarryPreviewPlanRefs, action:String,
			roles:Array<String>, effects:Array<EffectId>, receipt:String):caf.system.cafops.CafopsPreviewOperation {
		return {
			id: id(operationId),
			phase: CafopsPreviewPhase.Configure,
			kind: kind,
			toolPlanRef: planRefs.toolPlan,
			adapterAttemptPlanRef: planRefs.adapterAttemptPlan,
			action: actionRef(action),
			requiredArtifactRoles: [for (role in roles) id(role)],
			requiredEffects: effects.copy(),
			receiptExpectationRef: id(receipt)
		};
	}

	static function runtimeEffects():Array<EffectId> {
		return [
			GameCarryEffectPolicy.previewObservationEffectId(),
			ProcessAdapterRuntimeEffectIds.processSpawn(),
			ProcessAdapterRuntimeEffectIds.fileRead(),
			ProcessAdapterRuntimeEffectIds.lifecycleWrite()
		];
	}

	static function actionRef(value:String):ActionRef {
		return {
			id: switch ActionId.create(value) {
				case Ok(result): result;
				case Err(_): throw "invalid GameCarry preview Action ID";
			},
			version: 1
		};
	}
}
