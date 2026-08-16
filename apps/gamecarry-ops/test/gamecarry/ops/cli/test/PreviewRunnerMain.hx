package gamecarry.ops.cli.test;

import caf.host.process.ProcessHostComposition;
import caf.host.process.ProcessHostComposition.GameCarryPreviewProcessInput;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ModuleId;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.ProvenanceRef;
import caf.system.artifact_store.ArtifactStoreInput;
import caf.system.cafops.CafopsPreviewExecution;
import caf.system.cafops.CafopsPreviewReceiptSetValidator;
import caf.system.cafops.CafopsPreviewRunner;
import caf.system.effect_policy.EffectPolicyApproval;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds.lifecycleWrite;
import caf.system.process_adapter_runtime.ProcessAdapterRuntimeEffectIds.processSpawn;
import caf.system.process_adapter_runtime.ProcessCancellation;
import gamecarry.ops.cli.BuildProvenance;
import gamecarry.ops.cli.preview.PreviewReceiptPublisher;
import gamecarry.ops.test.PreviewTestSupport;
import gamecarry.ops.test.PreviewTestSupport.PreviewGeneratedSet;
import haxe.Json;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.node.Buffer;
import js.node.Fs;
import js.node.Path;

/** Runs the three real GameCarry previews through Caf's fixed-port sequencer. **/
class PreviewRunnerMain {
	static function main():Void {
		final arguments = Sys.args();
		if (arguments.length != 5)
			throw "preview runner needs root, nginx path/digest, and Ansible path/digest";
		final root = Path.resolve(arguments[0]);
		final nginxPath = Path.resolve(arguments[1]);
		final nginxDigest = digest(arguments[2]);
		final ansiblePath = Path.resolve(arguments[3]);
		final ansibleDigest = digest(arguments[4]);
		final workRoot = directory(Path.join(root, "work"));
		final lifecycleRoot = directory(Path.join(root, "lifecycle"));
		final evidenceRoot = directory(Path.join(root, "evidence"));
		final set = PreviewTestSupport.generatedSet();
		final plan = PreviewTestSupport.plan();
		final paths = materializeInputs(workRoot, set);
		final operations:Array<NativeOperation> = [
			{
				executable: nginxPath,
				digest: nginxDigest,
				kind: id("caf:gamecarry:process-executable:nginx"),
				label: "nginx syntax validation",
				arguments: ["-t", "-p", workRoot, "-c", paths.nginxConfig]
			},
			{
				executable: ansiblePath,
				digest: ansibleDigest,
				kind: id("caf:gamecarry:process-executable:ansible-playbook"),
				label: "Ansible syntax validation",
				arguments: ["--syntax-check", "-i", "cafops_static_site,", paths.ansible]
			},
			{
				executable: ansiblePath,
				digest: ansibleDigest,
				kind: id("caf:gamecarry:process-executable:ansible-playbook"),
				label: "Ansible check and diff preview",
				arguments: [
					"--check", "--diff", "-i", "cafops_static_site,", paths.ansible, "--extra-vars", Json.stringify({
						ansible_become: false,
						ansible_connection: "local",
						cafops_current_link: paths.currentLink,
						cafops_nginx_site_path: paths.nginxSite,
						cafops_nginx_template: paths.nginxTemplate,
						cafops_release_archive: paths.releaseArchive,
						cafops_release_digest: set.release.artifact.digest.toString(),
						cafops_release_root: Path.join(paths.releasesRoot, set.release.artifact.digest.toString())
					})
				]
			}
		];
		final executions:Array<CafopsPreviewExecution> = [];
		for (index in 0...operations.length) {
			final action = plan.actionAt(index);
			final runId = id("caf:gamecarry:run:preview-" + index);
			final attemptId = id("caf:gamecarry:attempt:preview-" + index);
			final operation = operations[index];
			final port = require(ProcessHostComposition.composePreview(hostInput(action, plan.operationIdAt(index), operation,
				directory(Path.join(lifecycleRoot, "operation-" + index)), [for (entry in plan.artifactsAt(index)) entry.role.toString()])),
				"preview process composition");
			executions.push({
				port: port,
				receiptPort: new PreviewReceiptPublisher(plan, index, evidenceRoot, artifactInputs(plan, index, set)),
				runId: runId,
				attemptId: attemptId,
				cancellation: new ProcessCancellation()
			});
		}
		CafopsPreviewRunner.run(plan, executions).then(summary -> {
			final receiptDiagnostics = CafopsPreviewReceiptSetValidator.validate(plan, summary.receipts);
			final unchanged = !Fs.existsSync(paths.currentLink) && !Fs.existsSync(paths.nginxSite);
			Sys.print(Json.stringify({
				schema: "gamecarry.ops.native-preview-proof@1",
				attemptedOperations: summary.attemptedOperations,
				complete: summary.complete,
				diagnosticCount: summary.diagnostics.length,
				receiptCount: summary.receipts.length,
				receiptsValid: receiptDiagnostics.length == 0,
				publicationTargetsUnchanged: unchanged,
				statuses: [for (result in summary.results) switch result {
					case Completed(value): value.status;
					case TerminationPending(value, _): value.status;
				}]
			}) + "\n");
			if (!summary.complete || receiptDiagnostics.length != 0 || !unchanged)
				js.Node.process.exitCode = 1;
		}).catchError(_error -> {
			Sys.stderr().writeString("GameCarry native preview runner rejected unexpectedly\n");
			js.Node.process.exitCode = 1;
			return;
		});
	}

	static function hostInput(action:caf.protocol.Action, operationId:CafId, operation:NativeOperation, lifecycleRoot:String,
			expectedArtifactRoles:Array<String>):GameCarryPreviewProcessInput {
		final build = BuildProvenance.current();
		final implementation = digest(build.implementationDigest);
		final productEffects:Array<EffectRef> = [for (effect in action.effects) if (effect.id.toString() == "caf.effect.gamecarry.preview.observe") effect];
		return {
			action: action,
			adapterId: id("caf:gamecarry:process-adapter:" + Sha256.encode(action.action.id.toString()).substr(0, 24)),
			moduleId: moduleId("gamecarry.ops.preview-process-adapter"),
			sourceId: id("caf:gamecarry:source:preview-process-adapter"),
			operationId: operationId,
			executableKind: operation.kind,
			productEffects: productEffects,
			expectedArtifactRoles: expectedArtifactRoles,
			commandLabel: operation.label,
			nativeDebugRef: uri("caf://project/gamecarry/debug/native-preview"),
			implementationDigest: implementation,
			sourceRevisionDigest: implementation,
			sourceTreeDigest: derivedDigest(implementation, "source-tree"),
			manifestDigest: derivedDigest(implementation, action.action.id.toString()),
			activationProfileDigest: derivedDigest(implementation, "activation-profile"),
			contributionManifestDigest: derivedDigest(implementation, "contribution-manifest"),
			activationInputDigest: derivedDigest(implementation, "activation-input"),
			activationOutputDigest: derivedDigest(implementation, "activation-output"),
			executableRoot: Path.dirname(operation.executable),
			workingRoot: Path.dirname(Path.dirname(lifecycleRoot)),
			executablePath: operation.executable,
			workingDirectory: Path.dirname(lifecycleRoot),
			executableDigest: operation.digest,
			arguments: operation.arguments,
			timeoutMs: 30000,
			outputLimitBytes: 262144,
			gracefulTerminationMs: 500,
			lifecycleRoot: lifecycleRoot,
			approvals: approvals(action),
			provenance: provenance(implementation),
			outputCallback: (_stdout:Bytes, _stderr:Bytes) -> {}
		};
	}

	static function approvals(action:caf.protocol.Action):Array<EffectPolicyApproval> {
		final result:Array<EffectPolicyApproval> = [];
		for (effect in action.effects) {
			if (effect.id.toString() == processSpawn().toString() || effect.id.toString() == lifecycleWrite().toString()) {
				result.push({
					id: id("caf:gamecarry:effect-approval:" + Sha256.encode(action.id.toString() + effect.id.toString()).substr(0, 32)),
					effectId: effect.id,
					target: effect.target,
					approvedBy: action.requestedBy,
					reason: "local disposable preview process and private lifecycle journal"
				});
			}
		}
		return result;
	}

	static function materializeInputs(root:String, set:PreviewGeneratedSet):PreviewPaths {
		final releaseRoot = directory(Path.join(root, "release"));
		final releasesRoot = directory(Path.join(root, "releases"));
		final releaseArchive = Path.join(root, "release.zip");
		final ansible = Path.join(root, "site.yml");
		final nginxTemplate = Path.join(root, "site.conf.j2");
		final nginxCandidate = Path.join(root, "syntax-site.conf");
		final nginxSite = Path.join(root, "published-site.conf");
		final nginxConfig = Path.join(root, "nginx.conf");
		Fs.writeFileSync(releaseArchive, Buffer.hxFromBytes(set.release.artifact.bytes));
		Fs.writeFileSync(ansible, Buffer.hxFromBytes(set.ansible.artifact.bytes));
		Fs.writeFileSync(nginxTemplate, Buffer.hxFromBytes(set.nginx.artifact.bytes));
		Fs.writeFileSync(nginxCandidate, set.nginx.artifact.bytes.toString().split("{{ cafops_release_root }}").join(releaseRoot));
		Fs.writeFileSync(nginxConfig, [
			"error_log stderr;",
			'pid "${Path.join(root, "nginx.pid")}";',
			"events {}",
			"http {",
			"  access_log off;",
			'  include "$nginxCandidate";',
			"}",
			""
		].join("\n"));
		return {
			releaseArchive: releaseArchive,
			ansible: ansible,
			nginxTemplate: nginxTemplate,
			nginxSite: nginxSite,
			nginxConfig: nginxConfig,
			releasesRoot: releasesRoot,
			currentLink: Path.join(root, "current")
		};
	}

	static function artifactInputs(plan:caf.system.cafops.CafopsPreviewPlan, index:Int,
			set:PreviewGeneratedSet):Array<ArtifactStoreInput> {
		final byId = new Map<String, Bytes>();
		byId.set(set.release.artifact.artifact.id.toString(), set.release.artifact.bytes);
		byId.set(set.nginx.artifact.artifact.id.toString(), set.nginx.artifact.bytes);
		byId.set(set.ansible.artifact.artifact.id.toString(), set.ansible.artifact.bytes);
		return [for (entry in plan.artifactsAt(index)) {
			final bytes = requiredBytes(byId.get(entry.artifact.id.toString()));
			{artifact: entry.artifact, bytes: bytes};
		}];
	}

	static function requiredBytes(bytes:Null<Bytes>):Bytes {
		if (bytes == null)
			throw "planned preview artifact bytes are missing";
		return bytes;
	}

	static function directory(path:String):String {
		if (!Fs.existsSync(path)) Fs.mkdirSync(path, 448);
		return Fs.realpathSync(path);
	}

	static function provenance(value:Digest):ProvenanceRef
		return {
			source: {label: "GameCarry native preview host", uri: uri("caf://project/gamecarry/source/native-preview-host")},
			role: provenanceRole("caf.provenance.generated-by"),
			digest: value
		};

	static function derivedDigest(seed:Digest, label:String):Digest
		return digest("sha256:" + Sha256.encode(seed.toString() + "\n" + label));

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, label:String):T
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(value -> value.code.toString() + ":" + value.message).join("|");
		};

	static function id(value:String):CafId
		return switch CafId.create(value) {case Ok(result): result; case Err(_): throw "invalid preview Caf ID: " + value;};

	static function moduleId(value:String):ModuleId
		return switch ModuleId.create(value) {case Ok(result): result; case Err(_): throw "invalid preview module ID";};

	static function uri(value:String):CafUri
		return switch CafUri.create(value) {case Ok(result): result; case Err(_): throw "invalid preview URI";};

	static function provenanceRole(value:String):ProvenanceRoleId
		return switch ProvenanceRoleId.create(value) {case Ok(result): result; case Err(_): throw "invalid preview provenance role";};

	static function digest(value:String):Digest
		return switch Digest.create(value) {case Ok(result): result; case Err(_): throw "invalid preview digest";};
}

private typedef NativeOperation = {
	final executable:String;
	final digest:Digest;
	final kind:CafId;
	final label:String;
	final arguments:Array<String>;
}

private typedef PreviewPaths = {
	final releaseArchive:String;
	final ansible:String;
	final nginxTemplate:String;
	final nginxSite:String;
	final nginxConfig:String;
	final releasesRoot:String;
	final currentLink:String;
}
