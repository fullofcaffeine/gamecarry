package caf.workflows;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.cml_authoring.CmlHxCafId;
import caf.system.test_strategy.TestLaneExecutionPosture;
import caf.system.test_strategy.TestLaneKind;
import caf.system.test_strategy.TestLaneMarkup;
import caf.system.test_strategy.TestLaneSpec;
import caf.system.test_strategy.TestStrategyHxxAuthoring.*;
import caf.system.test_strategy.TestStrategyMarkupAuthoring.testLaneFromMarkup;
import caf.test.TestRunEvidenceProfile;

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
	public static inline final SuiteId:CmlHxCafId = "caf:test-suite:gamecarry:ci-verify";
	public static inline final SmokeSuiteId:CmlHxCafId = "caf:test-suite:gamecarry:user-story-smoke";
	public static inline final CheckGateLane:CmlHxCafId = "caf:test-lane:gamecarry:ci-verify";
	public static inline final WebSmokeLane:CmlHxCafId = "caf:test-lane:gamecarry:smoke:web";
	public static inline final DesktopSmokeLane:CmlHxCafId = "caf:test-lane:gamecarry:smoke:desktop";
	public static inline final AndroidSmokeLane:CmlHxCafId = "caf:test-lane:gamecarry:smoke:android";
	public static inline final DeviceJourneyLane:CmlHxCafId = "caf:test-lane:gamecarry:smoke:device-journey";
	public static inline final ChecksumsLane:CmlHxCafId = "caf:test-lane:gamecarry:verify-checksums";
	public static inline final GenesToolingLane:CmlHxCafId = "caf:test-lane:gamecarry:verify-genes-tooling";
	public static inline final LockLane:CmlHxCafId = "caf:test-lane:gamecarry:verify-lock";
	public static inline final ToolchainLane:CmlHxCafId = "caf:test-lane:gamecarry:toolchain-check";
	public static inline final DeterminismLane:CmlHxCafId = "caf:test-lane:gamecarry:test-determinism";
	public static inline final BeadsPreflightLane:CmlHxCafId = "caf:test-lane:gamecarry:test-beads-preflight";
	public static inline final BootstrapLane:CmlHxCafId = "caf:test-lane:gamecarry:test-bootstrap";
	public static inline final CafeteraContractLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cafetera-contract";
	public static inline final ContractsLane:CmlHxCafId = "caf:test-lane:gamecarry:test-contracts-hx";
	public static inline final DesignTokensLane:CmlHxCafId = "caf:test-lane:gamecarry:test-design-tokens";
	public static inline final EngineLane:CmlHxCafId = "caf:test-lane:gamecarry:test-engine-hx";
	public static inline final MinecraftBedrockLane:CmlHxCafId = "caf:test-lane:gamecarry:test-minecraft-bedrock-hx";
	public static inline final NativeTreeHelperLane:CmlHxCafId = "caf:test-lane:gamecarry:test-native-tree-helper";
	public static inline final CloudCoreLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cloud-core-hx";
	public static inline final StorageDropboxLane:CmlHxCafId = "caf:test-lane:gamecarry:test-storage-dropbox-hx";
	public static inline final ElectronLane:CmlHxCafId = "caf:test-lane:gamecarry:test-electron-hx";
	public static inline final ReactNativeLane:CmlHxCafId = "caf:test-lane:gamecarry:test-react-native-hx";
	public static inline final ExpoLane:CmlHxCafId = "caf:test-lane:gamecarry:test-expo-hx";
	public static inline final OpsCoreLane:CmlHxCafId = "caf:test-lane:gamecarry:test-gamecarry-ops-hx";
	public static inline final OpsAppLane:CmlHxCafId = "caf:test-lane:gamecarry:test-gamecarry-ops";
	public static inline final PlatformNodeLane:CmlHxCafId = "caf:test-lane:gamecarry:test-platform-node";
	public static inline final CloudAuthCoreLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cloud-auth-hx";
	public static inline final CloudAuthHostLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cloud-auth-better-auth";
	public static inline final CloudServiceLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cloud-service-hx";
	public static inline final CloudRpcLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cloud-rpc-hx";
	public static inline final CliLane:CmlHxCafId = "caf:test-lane:gamecarry:test-cli";
	public static inline final WebRendererLane:CmlHxCafId = "caf:test-lane:gamecarry:test-web-react-proof";
	public static inline final DesktopLane:CmlHxCafId = "caf:test-lane:gamecarry:test-desktop";
	public static inline final MobileLane:CmlHxCafId = "caf:test-lane:gamecarry:test-mobile";
	public static inline final WebLandingLane:CmlHxCafId = "caf:test-lane:gamecarry:test-web-landing";
	public static inline final SecretsLane:CmlHxCafId = "caf:test-lane:gamecarry:test-secrets";
	public static inline final FormatLane:CmlHxCafId = "caf:test-lane:gamecarry:format-check";
	public static inline final AuditLane:CmlHxCafId = "caf:test-lane:gamecarry:audit-dependencies";

	static inline final Owner:CmlHxCafId = "caf:gamecarry:project:main";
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
			lower(designTokensMarkup()),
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

	/** Returns the user-story smoke lanes without adding them to `ci:verify`. **/
	public static function smokeLanes():Array<TestLaneSpec> {
		return [
			lower(smokeMarkup(WebSmokeLane, "test:smoke:web", "pnpm:root:test:smoke:web", TestLaneExecutionPosture.ParallelCandidate)),
			lower(smokeMarkup(DesktopSmokeLane, "test:smoke:desktop", "pnpm:root:test:smoke:desktop", TestLaneExecutionPosture.Exclusive)),
			lower(androidSmokeMarkup()),
			lower(smokeMarkup(DeviceJourneyLane, "@gamecarry/cli journey", "pnpm:@gamecarry/cli:journey", TestLaneExecutionPosture.ParallelCandidate))
		];
	}

	/** Returns all declared verification lanes for workspace projections. **/
	public static function workspaceLanes():Array<TestLaneSpec> {
		return lanes().concat(smokeLanes());
	}

	/** Returns the exact package-script selections below the aggregate gate. **/
	public static function nativeSelections():Array<String> {
		final values = lanes();
		values.pop();
		return [for (lane in values) lane.selection[0]];
	}

	/** Returns the exact package-script selections of the smoke lanes. **/
	public static function smokeNativeSelections():Array<String> {
		return [for (lane in smokeLanes()) lane.selection[0]];
	}

	public static function checksumsMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={ChecksumsLane} laneKind={TestLaneKind.Check} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="verify:checksums">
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
			<testLane suite={SuiteId} lane={LockLane} laneKind={TestLaneKind.Check} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="verify:lock">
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

	public static function designTokensMarkup():TestLaneMarkup
		return writeLane(DesignTokensLane, ContractsLane, "@gamecarry/design-tokens test", "pnpm:@gamecarry/design-tokens:test");

	public static function engineMarkup():TestLaneMarkup
		return writeLane(EngineLane, DesignTokensLane, "@gamecarry/engine-hx test", "pnpm:@gamecarry/engine-hx:test");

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
			<testLane suite={SuiteId} lane={AuditLane} laneKind={TestLaneKind.Check} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="audit:dependencies">
				<dependencyLaneRef>{FormatLane}</dependencyLaneRef><selection>pnpm:root:audit:dependencies</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	public static function checkGateMarkup():TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={CheckGateLane} laneKind={TestLaneKind.Check} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="ci:verify">
				<dependencyLaneRef>{AuditLane}</dependencyLaneRef><selection>pnpm:root:ci:verify</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function basicLane(laneId:CmlHxCafId, dependency:CmlHxCafId, binding:String, selectionToken:String):TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={laneId} laneKind={TestLaneKind.Check} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml={binding}>
				<dependencyLaneRef>{dependency}</dependencyLaneRef><selection>{selectionToken}</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function writeLane(laneId:CmlHxCafId, dependency:CmlHxCafId, binding:String, selectionToken:String):TestLaneMarkup {
		return
			<testLane suite={SuiteId} lane={laneId} laneKind={TestLaneKind.Integration} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml={binding}>
				<dependencyLaneRef>{dependency}</dependencyLaneRef><selection>{selectionToken}</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	static function smokeMarkup(laneId:CmlHxCafId, binding:String, selectionToken:String,
			executionPosture:TestLaneExecutionPosture):TestLaneMarkup {
		return
			<testLane suite={SmokeSuiteId} lane={laneId} laneKind={TestLaneKind.Smoke} owner={Owner} executionPosture={executionPosture} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml={binding}>
				<selection>{selectionToken}</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
				<adapter kind="caf.test-runner.node-script-compat" supported={false} reason={AdapterReason} />
				<provenance label="GameCarry verification CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</testLane>;
	}

	/**
		The runner creates a private virtual device, starts it and installs the
		app. It stops the emulator and removes the device on exit. Gradle may
		need the network to resolve uncached dependencies.
	**/
	static function androidSmokeMarkup():TestLaneMarkup {
		return
			<testLane suite={SmokeSuiteId} lane={AndroidSmokeLane} laneKind={TestLaneKind.Smoke} owner={Owner} executionPosture={TestLaneExecutionPosture.Exclusive} runner="caf.capability.test-runner" action="caf.action.run-test-lane" evidenceProfile={EvidenceProfile} command="pnpm" hxml="test:smoke:mobile:android">
				<selection>pnpm:root:test:smoke:mobile:android</selection>
				<expectedEffect>caf.effect.process.spawn</expectedEffect><expectedEffect>caf.effect.fs.read</expectedEffect><expectedEffect>caf.effect.fs.write</expectedEffect><expectedEffect>caf.effect.network.egress</expectedEffect><expectedEffect>caf.effect.process.lifecycle.write</expectedEffect><expectedEffect>caf.effect.artifact.write</expectedEffect>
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

}
