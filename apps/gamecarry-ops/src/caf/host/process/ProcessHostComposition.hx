package caf.host.process;

import caf.adapter.ProcessAdapterDescriptor;
import caf.module.ExecutionTier;
import caf.module.LockedModuleSource;
import caf.module.ModuleActivationContributionFamily;
import caf.module.ModuleContributionSections;
import caf.module.ModuleManifestWire;
import caf.module.ModuleResolvedActivationContext;
import caf.module.ModuleResolvedActivationContextArtifact;
import caf.module.ModuleResolvedActivationContextCodec;
import caf.module.ModuleResolvedActivationLabel;
import caf.module.SourceKind;
import caf.module.TrustTier;
import caf.module.WorkspaceLockArtifact;
import caf.module.WorkspaceLockWire;
import caf.protocol.Action;
import caf.protocol.AuthorityClass;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.Diagnostic;
import caf.protocol.Digest;
import caf.protocol.EffectId;
import caf.protocol.EffectRef;
import caf.protocol.MediaType;
import caf.protocol.ModuleId;
import caf.protocol.ModuleVersion;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.RevisionRef;
import caf.protocol.SchemaId;
import caf.protocol.WireValue;
import caf.system.effect_policy.EffectPolicyApproval;
import caf.system.effect_policy.EffectPolicyContracts.evaluateEffectPolicy;
import caf.system.effect_policy.EffectPolicyDecision;
import caf.system.effect_policy.EffectPolicyRisk;
import caf.system.effect_policy.EffectPolicyRule;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds.fileRead;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds.lifecycleWrite;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds.processSpawn;
import caf.system.process_adapter_runtime.ProcessExecutionPort;
import caf.system.process_adapter_runtime.internal.ProcessPolicyGate;
import caf.system.process_adapter_runtime.internal.ProcessRuntimeComposer;
import caf.system.process_adapter_runtime.internal.ProcessRuntimeComposer.ProcessAdapterSourceExpectation;
import caf.system.process_adapter_runtime.internal.ProcessRuntimeComposer.ProcessHostCompositionInput;
import haxe.io.Bytes;

/**
	Trusted GameCarry host composition for one fixed preview process.

	This class exists because Caf reserves this exact type as the only supported
	caller of its native composer. The product host supplies all executable and
	policy facts before request handling. Callers receive only ProcessExecutionPort.
**/
class ProcessHostComposition {
	/** Builds one immutable process port from reviewed product and machine facts. **/
	public static function composePreview(input:GameCarryPreviewProcessInput):Outcome<ProcessExecutionPort, Array<Diagnostic>> {
		final descriptor = descriptor(input);
		final source = lockedSource(input, descriptor);
		final workspace = workspaceArtifact(input, source);
		final activation = activationArtifact(input, source);
		final expectation:ProcessAdapterSourceExpectation = {
			workspaceLockDigest: workspace.digest,
			activationContextDigest: activation.digest,
			module: source.module,
			sourceRevisionDigest: input.sourceRevisionDigest,
			sourceTreeDigest: input.sourceTreeDigest,
			manifestDigest: input.manifestDigest,
			implementationDigest: input.implementationDigest
		};
		final composition:ProcessHostCompositionInput = {
			workspaceLock: workspace,
			activationContext: activation,
			sourceExpectation: expectation,
			descriptor: descriptor,
			operation: {
				id: input.operationId,
				action: input.action.action,
				executableKind: input.executableKind,
				requiredEffects: copyEffects(input.productEffects),
				arguments: input.arguments.copy()
			},
			policy: new PreviewPolicyGate(input.approvals),
			executableRoot: input.executableRoot,
			workingRoot: input.workingRoot,
			binding: {
				kind: input.executableKind,
				nativePath: input.executablePath,
				nativeWorkingDirectory: input.workingDirectory,
				expectedDigest: input.executableDigest
			},
			limits: {
				timeoutMs: input.timeoutMs,
				outputLimitBytes: input.outputLimitBytes,
				gracefulTerminationMs: input.gracefulTerminationMs
			},
			lifecycleRoot: input.lifecycleRoot,
			restoredReservations: [],
			outputCallback: input.outputCallback
		};
		return switch ProcessRuntimeComposer.composeOne(composition) {
			case Ok(runtime): Ok(runtime.executionPort());
			case Err(diagnostics): Err(diagnostics);
		};
	}

	static function descriptor(input:GameCarryPreviewProcessInput):ProcessAdapterDescriptor {
		return {
			id: input.adapterId,
			owner: input.moduleId,
			implementationDigest: input.implementationDigest,
			actions: [input.action.action],
			declaredEffects: [for (effect in input.action.effects) effect.id],
			effectPolicyRequired: true,
			expectedArtifactRoles: input.expectedArtifactRoles.copy(),
			terminalReceiptRequired: true,
			commandLabel: input.commandLabel,
			nativeDebugRef: input.nativeDebugRef,
			metadata: WireValue.NullValue
		};
	}

	static function lockedSource(input:GameCarryPreviewProcessInput, descriptor:ProcessAdapterDescriptor):LockedModuleSource {
		return {
			module: {id: descriptor.owner, version: moduleVersion("1.0.0")},
			source: {
				sourceId: input.sourceId,
				kind: sourceKind("caf.source.in-repo-system"),
				uri: null,
				repository: null,
				revision: RevisionRef.Content(input.sourceRevisionDigest),
				sourceRevisionDigest: input.sourceRevisionDigest,
				sourceTreeDigest: input.sourceTreeDigest,
				subdir: null
			},
			manifest: {
				uri: null,
				schema: ModuleManifestWire.schema(),
				mediaType: mediaType("application/json"),
				digest: input.manifestDigest
			},
			contributions: {
				schemas: [],
				projectors: [],
				actions: [{
					action: input.action.action,
					owner: descriptor.owner,
					protocolVersion: 1,
					implementationDigest: descriptor.implementationDigest,
					declaredEffects: descriptor.declaredEffects.copy()
				}],
				dataPacks: []
			},
			trust: {
				sourceTrustTier: trustTier("caf.trust.first-party"),
				executionTier: executionTier("caf.execution.process-adapter"),
				effectPolicyRequired: true
			},
			license: {
				licenseExpression: "Apache-2.0",
				licenseFile: null,
				licenseFileDigest: null,
				copyrightOwner: null,
				sourceProvenance: [input.provenance],
				publicationAllowed: false,
				notes: "GameCarry-local preview adapter; not a published Caf module."
			},
			provenance: [input.provenance],
			requiredProfiles: []
		};
	}

	static function workspaceArtifact(input:GameCarryPreviewProcessInput, source:LockedModuleSource):WorkspaceLockArtifact {
		return switch WorkspaceLockWire.artifact({
			schema: WorkspaceLockWire.schema(),
			workspace: cafId("caf:gamecarry:workspace:preview-process-host"),
			lockId: cafId("caf:gamecarry:workspace-lock:preview-process-host"),
			authority: AuthorityClass.Authored,
			source: {uri: cafUri("caf://project/gamecarry/lock/preview-process-host"), label: "GameCarry preview process host lock"},
			provenance: [input.provenance],
			protocol: {
				lockSchema: WorkspaceLockWire.schema(),
				moduleManifest: ModuleManifestWire.schema(),
				resourceManifest: {id: schemaId("caf.resource-manifest"), version: 1},
				vfsDescriptorProtocol: 1,
				schemaContributionProtocol: 1,
				projectorContributionProtocol: 1,
				actionContributionProtocol: 1
			},
			modules: [source],
			selectedProviders: [],
			targetProfiles: []
		}) {
			case Ok(value): value;
			case Err(diagnostics): throw diagnosticSummary("GameCarry preview workspace lock", diagnostics);
		};
	}

	static function activationArtifact(input:GameCarryPreviewProcessInput, source:LockedModuleSource):ModuleResolvedActivationContextArtifact {
		final sections:ModuleContributionSections = {
			schemas: [],
			projectors: [],
			actions: source.contributions.actions.copy(),
			surfaces: [],
			phases: [],
			testLanes: [],
			resources: [],
			docs: [],
			generators: []
		};
		final context:ModuleResolvedActivationContext = {
			schema: ModuleResolvedActivationContextCodec.schema(),
			authority: AuthorityClass.Derived,
			id: cafId("caf:gamecarry:module-activation-context:preview-process-host"),
			sourceActivationProfile: {
				ref: cafId("caf:gamecarry:module-activation-profile:preview-process-host"),
				digest: input.activationProfileDigest
			},
			importedProfiles: [],
			moduleInputs: [{
				module: source.module,
				sourceLockDigest: source.source.sourceRevisionDigest,
				moduleManifestDigest: source.manifest.digest,
				contributionManifestDigest: input.contributionManifestDigest
			}],
			targetProfiles: [],
			diagnosticsPolicies: [],
			familyResolverOutputs: [{
				family: ModuleActivationContributionFamily.Actions,
				resolverRef: cafId("caf:gamecarry:family-resolver:preview-process-actions"),
				inputDigest: input.activationInputDigest,
				outputDigest: input.activationOutputDigest,
				diagnostics: []
			}],
			acceptedContributions: sections,
			effectiveSurfaceConfigs: [],
			disabledReasons: [],
			generatedGlueRequests: [],
			labels: [ModuleResolvedActivationLabel.Selected, ModuleResolvedActivationLabel.Derived],
			diagnostics: [],
			provenance: [input.provenance]
		};
		return switch ModuleResolvedActivationContextCodec.artifact(context) {
			case Ok(value): value;
			case Err(diagnostics): throw diagnosticSummary("GameCarry preview activation context", diagnostics);
		};
	}

	static function copyEffects(values:Array<EffectRef>):Array<EffectRef>
		return [for (value in values) {id: value.id, target: value.target}];

	static function diagnosticSummary(label:String, values:Array<Diagnostic>):String
		return label + " failed: " + [for (value in values) value.code.toString() + ":" + value.message].join("|");

	static function cafId(value:String):CafId
		return switch CafId.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host Caf ID";};

	static function cafUri(value:String):CafUri
		return switch CafUri.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host URI";};

	static function schemaId(value:String):SchemaId
		return switch SchemaId.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host schema ID";};

	static function moduleVersion(value:String):ModuleVersion
		return switch ModuleVersion.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host module version";};

	static function sourceKind(value:String):SourceKind
		return switch SourceKind.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host source kind";};

	static function trustTier(value:String):TrustTier
		return switch TrustTier.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host trust tier";};

	static function executionTier(value:String):ExecutionTier
		return switch ExecutionTier.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host execution tier";};

	static function mediaType(value:String):MediaType
		return switch MediaType.create(value) {case Ok(result): result; case Err(_): throw "invalid GameCarry host media type";};
}

/** Reviewed product and machine inputs captured before one preview Action. **/
typedef GameCarryPreviewProcessInput = {
	final action:Action;
	final adapterId:CafId;
	final moduleId:ModuleId;
	final sourceId:CafId;
	final operationId:CafId;
	final executableKind:CafId;
	final productEffects:Array<EffectRef>;
	final expectedArtifactRoles:Array<String>;
	final commandLabel:String;
	final nativeDebugRef:CafUri;
	final implementationDigest:Digest;
	final sourceRevisionDigest:Digest;
	final sourceTreeDigest:Digest;
	final manifestDigest:Digest;
	final activationProfileDigest:Digest;
	final contributionManifestDigest:Digest;
	final activationInputDigest:Digest;
	final activationOutputDigest:Digest;
	final executableRoot:String;
	final workingRoot:String;
	final executablePath:String;
	final workingDirectory:String;
	final executableDigest:Digest;
	final arguments:Array<String>;
	final timeoutMs:Int;
	final outputLimitBytes:Int;
	final gracefulTerminationMs:Int;
	final lifecycleRoot:String;
	final approvals:Array<EffectPolicyApproval>;
	final provenance:ProvenanceRef;
	final outputCallback:(Bytes, Bytes) -> Void;
}

private final class PreviewPolicyGate implements ProcessPolicyGate {
	final approvals:Array<EffectPolicyApproval>;

	public function new(approvals:Array<EffectPolicyApproval>)
		this.approvals = approvals.copy();

	public function evaluate(action:Action):EffectPolicyDecision {
		final rules:Array<EffectPolicyRule> = [];
		for (effect in action.effects) {
			final kind = effect.id.toString();
			if (kind == "caf.effect.gamecarry.preview.observe" || kind == fileRead().toString())
				rules.push({effectId: effect.id, risk: EffectPolicyRisk.ReadOnly, approvalRequired: false});
			else if (kind == processSpawn().toString() || kind == lifecycleWrite().toString())
				rules.push({effectId: effect.id, risk: EffectPolicyRisk.LocalWrite, approvalRequired: true});
		}
		return evaluateEffectPolicy(action, rules, approvals, []);
	}
}
