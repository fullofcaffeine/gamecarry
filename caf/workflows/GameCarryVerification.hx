package caf.workflows;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.test_strategy.TestLaneMarkup;
import caf.system.test_strategy.TestLaneMarkupChild;
import caf.system.test_strategy.TestLaneSpec;
import caf.system.test_strategy.TestStrategyMarkupAuthoring.testLaneFromMarkup;
import caf.test.TestRunEvidenceProfile;

using StringTools;

/**
	The verification lanes that currently make up GameCarry's `pnpm ci:verify` gate.

	The declarations keep the stable lane order, package-script selections, and
	effect ceilings in CML. Package scripts remain the native compatibility
	entrypoints until GameCarry binds an action-backed Caf test runner. These
	declarations cannot start a process or claim that a check passed.

	Genes normally treats inline markup as React HXX. The local opt-out disables
	only that React rewrite so Cafetera's CML frontend can own these tags.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryVerification {
	public static inline final SuiteId = "caf:test-suite:gamecarry:ci-verify";
	public static inline final CheckGateLane = "caf:test-lane:gamecarry:ci-verify";
	public static inline final ChecksumsLane = "caf:test-lane:gamecarry:verify-checksums";
	public static inline final GenesToolingLane = "caf:test-lane:gamecarry:verify-genes-tooling";
	public static inline final LockLane = "caf:test-lane:gamecarry:verify-lock";
	public static inline final ToolchainLane = "caf:test-lane:gamecarry:toolchain-check";
	public static inline final DeterminismLane = "caf:test-lane:gamecarry:test-determinism";
	public static inline final BeadsPreflightLane = "caf:test-lane:gamecarry:test-beads-preflight";
	public static inline final BootstrapLane = "caf:test-lane:gamecarry:test-bootstrap";
	public static inline final CafeteraContractLane = "caf:test-lane:gamecarry:test-cafetera-contract";
	public static inline final ContractsLane = "caf:test-lane:gamecarry:test-contracts-hx";
	public static inline final EngineLane = "caf:test-lane:gamecarry:test-engine-hx";
	public static inline final MinecraftBedrockLane = "caf:test-lane:gamecarry:test-minecraft-bedrock-hx";
	public static inline final NativeTreeHelperLane = "caf:test-lane:gamecarry:test-native-tree-helper";
	public static inline final CloudCoreLane = "caf:test-lane:gamecarry:test-cloud-core-hx";
	public static inline final StorageDropboxLane = "caf:test-lane:gamecarry:test-storage-dropbox-hx";
	public static inline final ElectronLane = "caf:test-lane:gamecarry:test-electron-hx";
	public static inline final ReactNativeLane = "caf:test-lane:gamecarry:test-react-native-hx";
	public static inline final ExpoLane = "caf:test-lane:gamecarry:test-expo-hx";
	public static inline final OpsCoreLane = "caf:test-lane:gamecarry:test-gamecarry-ops-hx";
	public static inline final OpsAppLane = "caf:test-lane:gamecarry:test-gamecarry-ops";
	public static inline final PlatformNodeLane = "caf:test-lane:gamecarry:test-platform-node";
	public static inline final CloudAuthCoreLane = "caf:test-lane:gamecarry:test-cloud-auth-hx";
	public static inline final CloudAuthHostLane = "caf:test-lane:gamecarry:test-cloud-auth-better-auth";
	public static inline final CloudServiceLane = "caf:test-lane:gamecarry:test-cloud-service-hx";
	public static inline final CloudRpcLane = "caf:test-lane:gamecarry:test-cloud-rpc-hx";
	public static inline final CliLane = "caf:test-lane:gamecarry:test-cli";
	public static inline final WebRendererLane = "caf:test-lane:gamecarry:test-web-react-proof";
	public static inline final DesktopLane = "caf:test-lane:gamecarry:test-desktop";
	public static inline final MobileLane = "caf:test-lane:gamecarry:test-mobile";
	public static inline final WebLandingLane = "caf:test-lane:gamecarry:test-web-landing";
	public static inline final SecretsLane = "caf:test-lane:gamecarry:test-secrets";
	public static inline final FormatLane = "caf:test-lane:gamecarry:format-check";
	public static inline final AuditLane = "caf:test-lane:gamecarry:audit-dependencies";

	static inline final Owner = "caf:gamecarry:project:main";
	static inline final EvidenceProfile = TestRunEvidenceProfile.ActionBackedRunV1;
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/workflows/GameCarryVerification.hx";
	static inline final AdapterReason = "the CML lane declares action-backed evidence, but GameCarry has not yet supplied the native lifecycle observation and durable commit adapter";

	/** Returns every leaf lane in native execution order, followed by the aggregate gate. **/
	public static function lanes():Array<TestLaneSpec> {
		return [
			lower(checksumsMarkup()),
			lower(genesToolingMarkup()),
			lower(lockMarkup()),
			lower(toolchainMarkup()),
			lower(determinismMarkup()),
			lower(beadsPreflightMarkup()),
			lower(bootstrapMarkup()),
			lower(cafeteraContractMarkup()),
			lower(contractsMarkup()),
			lower(engineMarkup()),
			lower(minecraftBedrockMarkup()),
			lower(nativeTreeHelperMarkup()),
			lower(cloudCoreMarkup()),
			lower(storageDropboxMarkup()),
			lower(electronMarkup()),
			lower(reactNativeMarkup()),
			lower(expoMarkup()),
			lower(opsCoreMarkup()),
			lower(opsAppMarkup()),
			lower(platformNodeMarkup()),
			lower(cloudAuthCoreMarkup()),
			lower(cloudAuthHostMarkup()),
			lower(cloudServiceMarkup()),
			lower(cloudRpcMarkup()),
			lower(cliMarkup()),
			lower(webRendererMarkup()),
			lower(desktopMarkup()),
			lower(mobileMarkup()),
			lower(webLandingMarkup()),
			lower(secretsMarkup()),
			lower(formatMarkup()),
			lower(auditMarkup()),
			lower(checkGateMarkup())
		];
	}

	/** Returns the exact package-script selections below the aggregate gate. **/
	public static function nativeSelections():Array<String> {
		final values = lanes();
		values.pop();
		return [for (lane in values) lane.selection[0]];
	}

	public static function checksumsMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={ChecksumsLane} laneKind="caf.test-lane.check" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="verify:checksums">
				<selection>pnpm:root:verify:checksums</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	public static function genesToolingMarkup():TestLaneMarkup
		return basicLane(GenesToolingLane, ChecksumsLane, "verify:genes-tooling", "pnpm:root:verify:genes-tooling");

	public static function lockMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={LockLane} laneKind="caf.test-lane.check" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="verify:lock">
				<dependencyLaneRef>{GenesToolingLane}</dependencyLaneRef><selection>pnpm:root:verify:lock</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	public static function toolchainMarkup():TestLaneMarkup
		return basicLane(ToolchainLane, LockLane, "toolchain:check", "pnpm:root:toolchain:check");

	public static function determinismMarkup():TestLaneMarkup
		return writeLane(DeterminismLane, ToolchainLane, "test:determinism", "pnpm:root:test:determinism");

	public static function beadsPreflightMarkup():TestLaneMarkup
		return writeLane(BeadsPreflightLane, DeterminismLane, "test:beads-preflight", "pnpm:root:test:beads-preflight");

	public static function bootstrapMarkup():TestLaneMarkup
		return writeLane(BootstrapLane, BeadsPreflightLane, "test:bootstrap", "pnpm:root:test:bootstrap");

	public static function cafeteraContractMarkup():TestLaneMarkup
		return writeLane(CafeteraContractLane, BootstrapLane, "test:cafetera-contract", "pnpm:root:test:cafetera-contract");

	public static function contractsMarkup():TestLaneMarkup
		return writeLane(ContractsLane, CafeteraContractLane, "@gamecarry/contracts-hx test", "pnpm:@gamecarry/contracts-hx:test");

	public static function engineMarkup():TestLaneMarkup
		return writeLane(EngineLane, ContractsLane, "@gamecarry/engine-hx test", "pnpm:@gamecarry/engine-hx:test");

	public static function minecraftBedrockMarkup():TestLaneMarkup
		return writeLane(MinecraftBedrockLane, EngineLane, "@gamecarry/minecraft-bedrock-hx test", "pnpm:@gamecarry/minecraft-bedrock-hx:test");

	public static function nativeTreeHelperMarkup():TestLaneMarkup
		return writeLane(NativeTreeHelperLane, MinecraftBedrockLane, "@gamecarry/native-tree-helper test", "pnpm:@gamecarry/native-tree-helper:test");

	public static function cloudCoreMarkup():TestLaneMarkup
		return writeLane(CloudCoreLane, NativeTreeHelperLane, "@gamecarry/cloud-core-hx test", "pnpm:@gamecarry/cloud-core-hx:test");

	public static function storageDropboxMarkup():TestLaneMarkup
		return writeLane(StorageDropboxLane, CloudCoreLane, "@gamecarry/storage-dropbox-hx test", "pnpm:@gamecarry/storage-dropbox-hx:test");

	public static function electronMarkup():TestLaneMarkup
		return writeLane(ElectronLane, StorageDropboxLane, "@gamecarry/electron-hx test", "pnpm:@gamecarry/electron-hx:test");

	public static function reactNativeMarkup():TestLaneMarkup
		return writeLane(ReactNativeLane, ElectronLane, "@gamecarry/react-native-hx test", "pnpm:@gamecarry/react-native-hx:test");

	public static function expoMarkup():TestLaneMarkup
		return writeLane(ExpoLane, ReactNativeLane, "@gamecarry/expo-hx test", "pnpm:@gamecarry/expo-hx:test");

	public static function opsCoreMarkup():TestLaneMarkup
		return writeLane(OpsCoreLane, ExpoLane, "@gamecarry/gamecarry-ops-hx test", "pnpm:@gamecarry/gamecarry-ops-hx:test");

	public static function opsAppMarkup():TestLaneMarkup
		return writeLane(OpsAppLane, OpsCoreLane, "@gamecarry/gamecarry-ops test", "pnpm:@gamecarry/gamecarry-ops:test");

	public static function platformNodeMarkup():TestLaneMarkup
		return writeLane(PlatformNodeLane, OpsAppLane, "@gamecarry/platform-node test", "pnpm:@gamecarry/platform-node:test");

	public static function cloudAuthCoreMarkup():TestLaneMarkup
		return writeLane(CloudAuthCoreLane, PlatformNodeLane, "@gamecarry/cloud-auth-hx test", "pnpm:@gamecarry/cloud-auth-hx:test");

	public static function cloudAuthHostMarkup():TestLaneMarkup
		return writeLane(CloudAuthHostLane, CloudAuthCoreLane, "@gamecarry/cloud-auth-better-auth test", "pnpm:@gamecarry/cloud-auth-better-auth:test");

	public static function cloudServiceMarkup():TestLaneMarkup
		return writeLane(CloudServiceLane, CloudAuthHostLane, "@gamecarry/cloud-service-hx test", "pnpm:@gamecarry/cloud-service-hx:test");

	public static function cloudRpcMarkup():TestLaneMarkup
		return writeLane(CloudRpcLane, CloudServiceLane, "@gamecarry/cloud-rpc-hx test", "pnpm:@gamecarry/cloud-rpc-hx:test");

	public static function cliMarkup():TestLaneMarkup
		return writeLane(CliLane, CloudRpcLane, "@gamecarry/cli test", "pnpm:@gamecarry/cli:test");

	public static function webRendererMarkup():TestLaneMarkup
		return writeLane(WebRendererLane, CliLane, "@gamecarry/web-react-proof test", "pnpm:@gamecarry/web-react-proof:test");

	public static function desktopMarkup():TestLaneMarkup
		return writeLane(DesktopLane, WebRendererLane, "@gamecarry/desktop test", "pnpm:@gamecarry/desktop:test");

	public static function mobileMarkup():TestLaneMarkup
		return writeLane(MobileLane, DesktopLane, "@gamecarry/mobile test", "pnpm:@gamecarry/mobile:test");

	public static function webLandingMarkup():TestLaneMarkup
		return writeLane(WebLandingLane, MobileLane, "@gamecarry/web-landing test", "pnpm:@gamecarry/web-landing:test");

	public static function secretsMarkup():TestLaneMarkup
		return basicLane(SecretsLane, WebLandingLane, "test:secrets", "pnpm:root:test:secrets");

	public static function formatMarkup():TestLaneMarkup
		return basicLane(FormatLane, SecretsLane, "format:check", "pnpm:root:format:check");

	public static function auditMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={AuditLane} laneKind="caf.test-lane.check" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="audit:dependencies">
				<dependencyLaneRef>{FormatLane}</dependencyLaneRef><selection>pnpm:root:audit:dependencies</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	public static function checkGateMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={CheckGateLane} laneKind="caf.test-lane.check" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="ci:verify">
				<dependencyLaneRef>{AuditLane}</dependencyLaneRef><selection>pnpm:root:ci:verify</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function basicLane(laneId:String, dependency:String, binding:String, selectionToken:String):TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={laneId} laneKind="caf.test-lane.check" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml={binding}>
				<dependencyLaneRef>{dependency}</dependencyLaneRef><selection>{selectionToken}</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function writeLane(laneId:String, dependency:String, binding:String, selectionToken:String):TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={laneId} laneKind="caf.test-lane.integration" owner={Owner} executionPosture="exclusive" runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml={binding}>
				<dependencyLaneRef>{dependency}</dependencyLaneRef><selection>{selectionToken}</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function lower(markup:TestLaneMarkup):TestLaneSpec {
		return switch testLaneFromMarkup(markup) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry verification markup failed: "
					+ diagnostics.map(diagnostic -> diagnostic.code.toString() + ":" + diagnostic.message).join("|");
		};
	}

	static function testLane(attr:{
		final suite:String;
		final lane:String;
		final laneKind:String;
		final owner:String;
		final executionPosture:String;
		final runner:String;
		final action:String;
		final evidenceProfile:String;
		final command:String;
		final hxml:String;
		final children:Array<TestLaneMarkupChild>;
	}):TestLaneMarkup {
		return {
			suite: attr.suite,
			lane: attr.lane,
			laneKind: attr.laneKind,
			owner: attr.owner,
			executionPosture: attr.executionPosture,
			runner: attr.runner,
			action: attr.action,
			evidenceProfile: attr.evidenceProfile,
			command: attr.command,
			hxml: attr.hxml,
			children: attr.children
		};
	}

	static function selection(attr:{@:children final value:String;}):TestLaneMarkupChild
		return Selection(attr.value.trim());

	static function dependencyLaneRef(attr:{@:children final value:String;}):TestLaneMarkupChild
		return DependencyLaneRef(attr.value.trim());

	static function expectedEffect(attr:{@:children final value:String;}):TestLaneMarkupChild
		return ExpectedEffect(attr.value.trim());

	static function adapter(attr:{final kind:String; final supported:Bool; final reason:String;}):TestLaneMarkupChild
		return Adapter({kind: attr.kind, supported: attr.supported, reason: attr.reason});

	static function provenance(attr:{
		final label:String;
		@:optional final uri:String;
		final role:String;
		@:optional final digest:String;
	}):TestLaneMarkupChild
		return Provenance(attr.label, attr.uri, attr.role, attr.digest);
}
