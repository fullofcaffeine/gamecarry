package gamecarry.ops.cli.preview;

import caf.protocol.Action;
import caf.protocol.ActionEvent;
import caf.protocol.ActionEventKind;
import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.EffectReceiptStatus;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.Receipt;
import caf.protocol.ReceiptStatus;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.WireValue;
import caf.system.artifact_store.ArtifactStoreInput;
import caf.system.cafops.CafopsPreviewDiagnosticCodes.ReceiptSetInvalid;
import caf.system.cafops.CafopsPreviewPlan;
import caf.system.cafops.CafopsPreviewReceiptSetValidator;
import caf.system.cafops.CafopsPreviewTerminalReceiptPort;
import caf.system.evidence_store.EvidenceStoreContracts.persistActionRunEvidence;
import caf.system.process_adapter_runtime.ProcessAttemptResult;
import caf.system.process_adapter_runtime.ProcessAttemptRunResult;
import caf.system.process_adapter_runtime.ProcessAttemptStatus;
import caf.system.process_adapter_runtime.ProcessOutputDeliveryObservation;
import caf.system.process_adapter_runtime.node.NodeTrustedPath;
import haxe.io.Bytes;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Crypto;
import js.node.Fs;
import js.node.Fs.FsOpenFlag;
import js.node.Path;

/**
	Publishes one GameCarry preview receipt only after exact native observation.

	The publisher stores verified generated inputs and Caf's canonical action-run
	evidence bundle. Raw process output, native paths, arguments, and credentials
	never enter the durable record.
**/
final class PreviewReceiptPublisher implements CafopsPreviewTerminalReceiptPort {
	final plan:CafopsPreviewPlan;
	final index:Int;
	final root:String;
	final artifacts:Array<ArtifactStoreInput>;

	public function new(plan:CafopsPreviewPlan, index:Int, root:String, artifacts:Array<ArtifactStoreInput>) {
		this.plan = plan;
		this.index = index;
		this.root = Path.resolve(root);
		this.artifacts = [for (artifact in artifacts) {artifact: artifact.artifact, bytes: copyBytes(artifact.bytes)}];
		requirePrivateDirectory(this.root);
	}

	public function terminalReceipt(action:Action, runId:CafId, attemptId:CafId,
			result:ProcessAttemptRunResult):Outcome<Promise<Outcome<Receipt, Array<Diagnostic>>>, Array<Diagnostic>> {
		final completed = switch result {
			case Completed(value): value;
			case TerminationPending(_, _): return Err([invalid("pending process termination cannot publish a terminal preview receipt")]);
		};
		final identityDiagnostics = validateIdentity(action, runId, attemptId, completed);
		if (identityDiagnostics.length > 0)
			return Err(identityDiagnostics);
		final outcome = try publish(action, runId, attemptId, completed) catch (_:haxe.Exception) Err([
			invalid("durable GameCarry preview evidence publication failed")
		]);
		return Ok(resolved(outcome));
	}

	function publish(action:Action, runId:CafId, attemptId:CafId, result:ProcessAttemptResult):Outcome<Receipt, Array<Diagnostic>> {
		final succeeded = result.status == ProcessAttemptStatus.Succeeded
			&& result.outputDelivery == ProcessOutputDeliveryObservation.Delivered;
		final timestamp = now();
		final diagnostic = invalid("native preview did not produce a complete successful observation");
		final plannedArtifacts = [for (entry in plan.artifactsAt(index)) entry.artifact];
		final evidenceProvenance = [action.requestedBy, nativeProvenance(result)];
		final receipt:Receipt = {
			id: derivedId("receipt", action.id, runId),
			requestId: action.id,
			runId: runId,
			action: action.action,
			status: succeeded ? ReceiptStatus.Succeeded : ReceiptStatus.Failed,
			startedAt: timestamp,
			finishedAt: timestamp,
			output: succeeded ? plan.receiptOutputAt(index) : null,
			artifacts: plannedArtifacts,
			effects: [
				for (effectIndex in 0...action.effects.length)
					{
						effect: action.effects[effectIndex],
						status: succeeded ? EffectReceiptStatus.Succeeded : EffectReceiptStatus.Failed,
						artifactIds: succeeded && effectIndex == 0 ? [for (artifact in plannedArtifacts) artifact.id] : [],
						diagnostics: succeeded ? [] : [diagnostic],
						provenance: evidenceProvenance.copy()
					}
			],
			diagnostics: succeeded ? [] : [diagnostic],
			provenance: evidenceProvenance.copy()
		};
		final event:ActionEvent = {
			id: derivedId("event", action.id, runId),
			requestId: action.id,
			runId: runId,
			action: action.action,
			sequence: 1,
			kind: ActionEventKind.Accepted,
			observedAt: timestamp,
			details: observationWire(result, attemptId),
			artifactIds: [for (artifact in plannedArtifacts) artifact.id],
			diagnostics: succeeded ? [] : [diagnostic],
			provenance: evidenceProvenance.copy()
		};
		final evidence = switch persistActionRunEvidence(action, [event], [receipt], artifacts) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		if (succeeded) {
			final receiptDiagnostics = CafopsPreviewReceiptSetValidator.validateAttemptAt(plan, index, runId, receipt);
			if (receiptDiagnostics.length > 0)
				return Err(receiptDiagnostics);
		}
		final artifactsRoot = ensureDirectory(Path.join(root, "artifacts"));
		for (artifact in artifacts)
			publishExact(Path.join(artifactsRoot, artifact.artifact.digest.toString().substr("sha256:".length)), artifact.bytes);
		final runsRoot = ensureDirectory(Path.join(root, "runs"));
		publishExact(Path.join(runsRoot, action.id.toString().split(":").join("-") + ".json"), evidence.recordBytes);
		return Ok(receipt);
	}

	function validateIdentity(action:Action, runId:CafId, attemptId:CafId, result:ProcessAttemptResult):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		if (action.id.toString() != plan.actionAt(index).id.toString()
			|| result.actionId.toString() != action.id.toString()
			|| result.runId.toString() != runId.toString()
			|| result.attemptId.toString() != attemptId.toString()
			|| result.operationId.toString() != plan.operationIdAt(index).toString()) {
			diagnostics.push(invalid("native preview result does not belong to the exact planned Action, operation, run, and attempt"));
		}
		return diagnostics;
	}

	static function observationWire(result:ProcessAttemptResult, attemptId:CafId):WireValue {
		return ObjectValue([
			{name: "adapterId", value: StringValue(result.adapterId.toString())},
			{name: "adapterImplementationDigest", value: StringValue(result.adapterImplementationDigest.toString())},
			{name: "adapterSourceRevisionDigest", value: StringValue(result.adapterSourceRevisionDigest.toString())},
			{name: "attemptId", value: StringValue(attemptId.toString())},
			{name: "attempted", value: BoolValue(result.attempted)},
			{name: "closeObserved", value: BoolValue(result.closeObserved)},
			{name: "executableIntegrity", value: StringValue(result.executableIntegrity)},
			{name: "executableKind", value: StringValue(result.executableKind.toString())},
			{name: "expectedExecutableDigest", value: StringValue(result.expectedExecutableDigest.toString())},
			{name: "observedExecutableDigest", value: switch result.observedExecutableDigest {
				case null: NullValue;
				case value: StringValue(value.toString());
			}},
			{name: "operationId", value: StringValue(result.operationId.toString())},
			{name: "outputDelivery", value: StringValue(result.outputDelivery)},
			{name: "schema", value: StringValue("gamecarry.ops.preview-process-observation@1")},
			{name: "status", value: StringValue(result.status)}
		]);
	}

	static function nativeProvenance(result:ProcessAttemptResult):ProvenanceRef {
		return {
			source: {label: "GameCarry native preview adapter", uri: null},
			role: provenanceRole("caf.provenance.generated-by"),
			digest: result.adapterImplementationDigest
		};
	}

	static function publishExact(path:String, bytes:Bytes):Void {
		if (Fs.existsSync(path)) {
			if (Fs.lstatSync(path).isSymbolicLink() || !Fs.lstatSync(path).isFile() || Fs.lstatSync(path).nlink != 1
				|| Fs.readFileSync(path).hxToBytes().compare(bytes) != 0)
				throw "existing preview evidence differs from the exact immutable bytes";
			return;
		}
		final descriptor = Fs.openSync(path, FsOpenFlag.WriteCheck, 384);
		var failure:Null<haxe.Exception> = null;
		try {
			final buffer = Buffer.hxFromBytes(bytes);
			var written = 0;
			while (written < buffer.length) {
				final count = Fs.writeSync(descriptor, buffer, written, buffer.length - written);
				if (count < 1) throw "preview evidence write made no progress";
				written += count;
			}
			Fs.fsyncSync(descriptor);
		} catch (error:haxe.Exception) {
			failure = error;
		}
		try Fs.closeSync(descriptor) catch (error:haxe.Exception) if (failure == null) failure = error;
		if (failure != null) throw failure;
		syncDirectory(Path.dirname(path));
	}

	static function ensureDirectory(path:String):String {
		if (!Fs.existsSync(path)) {
			Fs.mkdirSync(path, 448);
			syncDirectory(Path.dirname(path));
		}
		requirePrivateDirectory(path);
		return path;
	}

	static function requirePrivateDirectory(path:String):Void {
		if (!NodeTrustedPath.privateDirectory(path, true))
			throw "preview evidence root must be one owner-private canonical directory with a trusted controlling path";
	}

	static function syncDirectory(path:String):Void {
		final descriptor = Fs.openSync(path, FsOpenFlag.Read, 0);
		try {
			Fs.fsyncSync(descriptor);
			Fs.closeSync(descriptor);
		} catch (error:haxe.Exception) {
			try Fs.closeSync(descriptor) catch (_:haxe.Exception) {}
			throw error;
		}
	}

	static function now():Rfc3339Timestamp {
		return switch Rfc3339Timestamp.create(new js.lib.Date().toISOString()) {
			case Ok(value): value;
			case Err(_): throw "native preview timestamp is not canonical";
		};
	}

	static function derivedId(kind:String, action:CafId, run:CafId):CafId {
		final suffix = haxe.crypto.Sha256.encode(kind + "\n" + action.toString() + "\n" + run.toString()).substr(0, 40);
		return switch CafId.create("caf:gamecarry:" + kind + ":preview-" + suffix) {
			case Ok(value): value;
			case Err(_): throw "derived preview evidence ID is invalid";
		};
	}

	static function copyBytes(value:Bytes):Bytes
		return value.sub(0, value.length);

	static function invalid(message:String):Diagnostic
		return DiagnosticTools.errorCode(ReceiptSetInvalid, message);

	static function provenanceRole(value:String):ProvenanceRoleId
		return switch ProvenanceRoleId.create(value) {
			case Ok(result): result;
			case Err(_): throw "native preview provenance role is invalid";
		};

	static function resolved<T>(value:T):Promise<T>
		return new Promise((resolve, _reject) -> resolve(value));
}
