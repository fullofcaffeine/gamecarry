package gamecarry.ops.test;

import caf.Workspace;
import caf.modules.CafeteraSources;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticCode;
import caf.protocol.DiagnosticTools;
import caf.protocol.Digest;
import caf.protocol.EffectReceiptStatus;
import caf.protocol.EffectRef;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.SourceRef;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.field;
import caf.test.ResolvedTestLane;
import caf.test.RunTestLaneActionRequest;
import caf.test.TestArtifactContracts;
import caf.test.TestLaneCatalog;
import caf.test.TestResolveService;
import caf.test.TestRunActionContract;
import caf.test.TestRunAdapterKind;
import caf.test.TestRunCaptureExtent;
import caf.test.TestRunCapturedStream;
import caf.test.TestRunDiagnosticCodes.TestRunIdentityMismatch;
import caf.test.TestRunDiagnosticCodes.TestRunLifecycleInvalid;
import caf.test.TestRunEffectIds;
import caf.test.TestRunEffectObservation;
import caf.test.TestRunEffectObserver;
import caf.test.TestRunLifecycleContract;
import caf.test.TestRunManagedChildDisposition;
import caf.test.TestRunNativeAttemptArtifact;
import caf.test.TestRunNativeAttemptObservation;
import caf.test.TestRunProcessOutcome;
import caf.test.TestRunSemanticResult;
import caf.test.TestRunSignal;
import caf.test.TestRunStopReason;
import caf.test.TestRunStopRequest;
import caf.test.TestRunStreamRole;
import caf.test.TestRunTerminationRequest;
import caf.test.TestRunTerminationStage;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;
import haxe.crypto.Sha256;
import haxe.io.Bytes;

/**
	Exercises Caf's generic test-run contract with one real GameCarry CML lane.

	This fixture creates portable Actions and native-observation candidates. It
	does not start a process, publish artifacts, create a terminal receipt, or
	make the currently unsupported GameCarry adapter available.
**/
class TestRunLifecycleTestSupport {
	public static function summary():String {
		final selected = selectedLane();
		final cleanRequest = request(selected, "clean");
		final clean = completed(cleanRequest, "clean");
		final cleanArtifact = artifact(cleanRequest, clean);
		final repeatedArtifact = artifact(cleanRequest, completed(cleanRequest, "clean"));
		if (cleanArtifact.bytes.toString() != repeatedArtifact.bytes.toString()
			|| cleanArtifact.digest.toString() != repeatedArtifact.digest.toString()) {
			throw "the same GameCarry test-run facts must create identical candidate bytes";
		}
		assertCandidateOwnsMutableInput(cleanRequest, clean);

		final startFailureRequest = request(selected, "start-failure");
		final startFailureArtifact = artifact(startFailureRequest, didNotStart(startFailureRequest, "start-failure"));
		final cancellationRequest = request(selected, "cancellation");
		final cancellationArtifact = artifact(cancellationRequest, cancelled(cancellationRequest, "cancellation"));
		final uncertainRequest = request(selected, "uncertain-child");
		final uncertainArtifact = artifact(uncertainRequest, uncertainChild(uncertainRequest, "uncertain-child"));

		final value:WireValue = ObjectValue([
			field("adapterKind", StringValue(selected.adapter.kind)),
			field("adapterSupported", BoolValue(selected.adapter.supported)),
			field("cleanActionId", StringValue(cleanRequest.action.id.toString())),
			field("cleanCandidateDigest", StringValue(cleanArtifact.digest.toString())),
			field("cleanSemanticResult", StringValue(TestRunSemanticResult.NotReported.toString())),
			field("didNotStartCandidateDigest", StringValue(startFailureArtifact.digest.toString())),
			field("interruptedCandidateDigest", StringValue(cancellationArtifact.digest.toString())),
			field("lane", StringValue(selected.lane)),
			field("nativeExecutionAttempted", BoolValue(false)),
			field("receiptPublished", BoolValue(false)),
			field("uncertainChildCandidateDigest", StringValue(uncertainArtifact.digest.toString()))
		]);
		return switch CanonicalJsonCodec.stringifyDocument(value) {
			case Ok(json): json;
			case Err(diagnostics): throw "test-run summary encoding failed: " + diagnosticSummary(diagnostics);
		};
	}

	public static function assertNegativeCases():Void {
		final selected = selectedLane();
		final cleanRequest = request(selected, "negative");
		final clean = completed(cleanRequest, "negative");
		final wrongBinding = copyObservation(clean, bindingDigest("c"), TestRunSemanticResult.NotReported);
		final inventedPass = copyObservation(clean, clean.nativeBindingDigest, TestRunSemanticResult.Passed);
		if (!hasCode(TestRunLifecycleContract.validate(cleanRequest, wrongBinding), TestRunIdentityMismatch)) {
			throw "a native observation for another binding must fail closed";
		}
		if (!hasCode(TestRunLifecycleContract.validate(cleanRequest, inventedPass), TestRunLifecycleInvalid)) {
			throw "the compatibility adapter must not invent semantic pass";
		}
		final reusedIdentity = switch TestRunActionContract.buildRequest({
			lane: selected,
			invocationId: cafId("caf:test-run:invocation:gamecarry:reused"),
			runId: cafId("caf:test-run:invocation:gamecarry:reused"),
			sourcePlanDigest: selectedPlanDigest(),
			nativeBindingDigest: bindingDigest("b"),
			requestedBy: provenance(),
			correlationId: null,
			causationId: null,
			deadline: null
		}) {
			case Ok(_): false;
			case Err(diagnostics): hasCode(diagnostics, TestRunIdentityMismatch);
		};
		if (!reusedIdentity) {
			throw "one identity must not represent both a test invocation and its run";
		}
	}

	static function selectedLane():ResolvedTestLane {
		final catalog = resolvedCatalog();
		final plan = require(TestArtifactContracts.buildPlan(catalog, {
			lanes: [GameCarryVerification.ChecksumsLane],
			suites: [],
			modules: [],
			tags: [],
			all: false,
			withDeps: true
		}), "GameCarry checksum test plan");
		if (plan.selectedLanes.length != 1) {
			throw "GameCarry checksum tracer must select exactly one lane";
		}
		final selected = plan.selectedLanes[0];
		if (selected.adapter.supported) {
			throw "the conformance tracer must not enable a native GameCarry adapter";
		}
		if (selected.adapter.kind != TestRunAdapterKind.NodeScriptCompatibility.toString()) {
			throw "the checksum lane must remain an explicitly limited compatibility adapter";
		}
		return selected;
	}

	static function selectedPlanDigest():Digest {
		final catalog = resolvedCatalog();
		final plan = require(TestArtifactContracts.buildPlan(catalog, {
			lanes: [GameCarryVerification.ChecksumsLane],
			suites: [],
			modules: [],
			tags: [],
			all: false,
			withDeps: true
		}), "GameCarry checksum test plan");
		return require(TestArtifactContracts.planArtifact(plan), "GameCarry checksum test-plan artifact").digest;
	}

	static function resolvedCatalog():TestLaneCatalog {
		final compiled = require(GameCarryWorkspaceCompiler.compile(Workspace.document(), registry()), "GameCarry workspace compile");
		final resolved = TestResolveService.resolve({
			compiledJson: compiled.bytes.toString(),
			compiledDigest: compiled.digest,
			workspaceLockDigest: bindingDigest("d"),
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
		return resolved.catalog;
	}

	static function request(lane:ResolvedTestLane, label:String):RunTestLaneActionRequest {
		return require(TestRunActionContract.buildRequest({
			lane: lane,
			invocationId: cafId("caf:test-run:invocation:gamecarry:" + label),
			runId: cafId("caf:test-run:run:gamecarry:" + label),
			sourcePlanDigest: selectedPlanDigest(),
			nativeBindingDigest: bindingDigest("b"),
			requestedBy: provenance(),
			correlationId: null,
			causationId: null,
			deadline: null
		}), "GameCarry test-run Action");
	}

	static function completed(request:RunTestLaneActionRequest, label:String):TestRunNativeAttemptObservation {
		return observation(request, label, timestamp("2026-08-15T14:00:00.1Z"), timestamp("2026-08-15T14:00:02Z"),
			TestRunProcessOutcome.Exited(0), TestRunStopRequest.NotRequested,
			TestRunManagedChildDisposition.CloseObserved(cafId("caf:test-run:child:gamecarry:" + label)),
			TestRunSemanticResult.NotReported, successfulEffects(request));
	}

	static function didNotStart(request:RunTestLaneActionRequest, label:String):TestRunNativeAttemptObservation {
		final effects = nativeEffects(request);
		return observation(request, label, null, timestamp("2026-08-15T14:00:02Z"), TestRunProcessOutcome.DidNotStart,
			TestRunStopRequest.NotRequested, TestRunManagedChildDisposition.NoChildCreated, TestRunSemanticResult.NotReported, [
				{
					effect: effects.process,
					observer: TestRunEffectObserver.ProcessAdapter,
					status: EffectReceiptStatus.Failed,
					artifactIds: [],
					diagnostics: [DiagnosticTools.errorCode(TestRunLifecycleInvalid, "bounded fixture process did not start")],
					provenance: [provenance()]
				},
				{
					effect: effects.filesystem,
					observer: TestRunEffectObserver.FilesystemAdapter,
					status: EffectReceiptStatus.Skipped,
					artifactIds: [],
					diagnostics: [DiagnosticTools.warningCode(TestRunLifecycleInvalid, "filesystem observation skipped after start failure")],
					provenance: [provenance()]
				},
				{
					effect: effects.lifecycle,
					observer: TestRunEffectObserver.ProcessAdapter,
					status: EffectReceiptStatus.Succeeded,
					artifactIds: [],
					diagnostics: [],
					provenance: [provenance()]
				}
			]);
	}

	static function cancelled(request:RunTestLaneActionRequest, label:String):TestRunNativeAttemptObservation {
		return observation(request, label, timestamp("2026-08-15T14:00:00.1Z"), timestamp("2026-08-15T14:00:02Z"),
			TestRunProcessOutcome.Signaled(signal("SIGTERM")),
			TestRunStopRequest.Requested(TestRunStopReason.Cancellation,
				[termination(TestRunTerminationStage.Graceful, "SIGTERM", "2026-08-15T14:00:01Z")]),
			TestRunManagedChildDisposition.CloseObserved(cafId("caf:test-run:child:gamecarry:" + label)),
			TestRunSemanticResult.NotReported, successfulEffects(request));
	}

	static function uncertainChild(request:RunTestLaneActionRequest, label:String):TestRunNativeAttemptObservation {
		return observation(request, label, timestamp("2026-08-15T14:00:00.1Z"), timestamp("2026-08-15T14:00:02Z"),
			TestRunProcessOutcome.CompletionUnobserved, TestRunStopRequest.NotRequested,
			TestRunManagedChildDisposition.StateUncertain(cafId("caf:test-run:child:gamecarry:" + label)),
			TestRunSemanticResult.NotReported, successfulEffects(request));
	}

	static function observation(request:RunTestLaneActionRequest, label:String, startedAt:Null<Rfc3339Timestamp>, observedAt:Rfc3339Timestamp,
			processOutcome:TestRunProcessOutcome, stopRequest:TestRunStopRequest, childDisposition:TestRunManagedChildDisposition,
			semanticResult:TestRunSemanticResult, effectObservations:Array<TestRunEffectObservation>):TestRunNativeAttemptObservation {
		return {
			requestId: request.action.id,
			invocationId: request.invocationId,
			runId: request.runId,
			sourcePlanDigest: request.sourcePlanDigest,
			nativeBindingDigest: request.nativeBindingDigest,
			adapterKind: TestRunAdapterKind.NodeScriptCompatibility,
			attemptedAt: timestamp("2026-08-15T14:00:00Z"),
			startedAt: startedAt,
			observedAt: observedAt,
			processOutcome: processOutcome,
			stopRequest: stopRequest,
			childDisposition: childDisposition,
			streams: streams(label),
			semanticResult: semanticResult,
			effectObservations: effectObservations,
			diagnostics: [],
			provenance: [provenance()]
		};
	}

	static function successfulEffects(request:RunTestLaneActionRequest):Array<TestRunEffectObservation> {
		final effects = nativeEffects(request);
		return [successfulEffect(effects.process, TestRunEffectObserver.ProcessAdapter),
			successfulEffect(effects.filesystem, TestRunEffectObserver.FilesystemAdapter),
			successfulEffect(effects.lifecycle, TestRunEffectObserver.ProcessAdapter)];
	}

	static function successfulEffect(effect:EffectRef, observer:TestRunEffectObserver):TestRunEffectObservation {
		return {
			effect: effect,
			observer: observer,
			status: EffectReceiptStatus.Succeeded,
			artifactIds: [],
			diagnostics: [],
			provenance: [provenance()]
		};
	}

	static function nativeEffects(request:RunTestLaneActionRequest):{process:EffectRef, filesystem:EffectRef, lifecycle:EffectRef} {
		var process:Null<EffectRef> = null;
		var filesystem:Null<EffectRef> = null;
		var lifecycle:Null<EffectRef> = null;
		for (effect in request.action.effects) {
			if (effect.id.toString() == TestRunEffectIds.processSpawnEffectId().toString())
				process = effect;
			if (effect.id.toString() == TestRunEffectIds.filesystemReadEffectId().toString())
				filesystem = effect;
			if (effect.id.toString() == TestRunEffectIds.processLifecycleWriteEffectId().toString())
				lifecycle = effect;
		}
		if (process == null || filesystem == null || lifecycle == null) {
			throw "GameCarry checksum Action is missing a native-owned effect";
		}
		return {process: process, filesystem: filesystem, lifecycle: lifecycle};
	}

	static function streams(label:String):Array<TestRunCapturedStream> {
		return [
			stream(TestRunStreamRole.Stdout, label + ":stdout", 0),
			stream(TestRunStreamRole.Stderr, label + ":stderr", 0),
			stream(TestRunStreamRole.RunnerLog, label + ":runner-log", 24)
		];
	}

	static function stream(role:TestRunStreamRole, idSuffix:String, capturedBytes:Int):TestRunCapturedStream {
		return {
			role: role,
			artifactId: cafId("caf:test-run:artifact:gamecarry:" + idSuffix),
			digest: streamDigest(capturedBytes),
			extent: TestRunCaptureExtent.Complete,
			capturedBytes: capturedBytes,
			limitBytes: null
		};
	}

	/** Returns the exact digest of the fixture's bounded zero-byte stream. **/
	static function streamDigest(capturedBytes:Int):Digest {
		return switch Digest.create("sha256:" + Sha256.make(Bytes.alloc(capturedBytes)).toHex()) {
			case Ok(value): value;
			case Err(_): throw "invalid GameCarry captured-stream digest";
		};
	}

	static function assertCandidateOwnsMutableInput(request:RunTestLaneActionRequest, input:TestRunNativeAttemptObservation):Void {
		final candidate = artifact(request, input);
		final expectedBytes = candidate.bytes.toString();
		final expectedStreams = candidate.observation.streams.length;
		final exposed = candidate.bytes;
		input.streams.pop();
		exposed.set(0, exposed.get(0) == 0 ? 1 : 0);
		if (candidate.bytes.toString() != expectedBytes || candidate.observation.streams.length != expectedStreams) {
			throw "candidate artifact must own its observation arrays and bytes";
		}
	}

	static function copyObservation(source:TestRunNativeAttemptObservation, nativeBindingDigest:Digest,
			semanticResult:TestRunSemanticResult):TestRunNativeAttemptObservation {
		return {
			requestId: source.requestId,
			invocationId: source.invocationId,
			runId: source.runId,
			sourcePlanDigest: source.sourcePlanDigest,
			nativeBindingDigest: nativeBindingDigest,
			adapterKind: source.adapterKind,
			attemptedAt: source.attemptedAt,
			startedAt: source.startedAt,
			observedAt: source.observedAt,
			processOutcome: source.processOutcome,
			stopRequest: source.stopRequest,
			childDisposition: source.childDisposition,
			streams: source.streams.copy(),
			semanticResult: semanticResult,
			effectObservations: source.effectObservations.copy(),
			diagnostics: source.diagnostics.copy(),
			provenance: source.provenance.copy()
		};
	}

	static function artifact(request:RunTestLaneActionRequest, observation:TestRunNativeAttemptObservation):TestRunNativeAttemptArtifact {
		return require(TestRunLifecycleContract.artifact(request, observation), "GameCarry native-attempt candidate");
	}

	static function termination(stage:TestRunTerminationStage, signalValue:String, requestedAt:String):TestRunTerminationRequest {
		return {stage: stage, signal: signal(signalValue), requestedAt: timestamp(requestedAt)};
	}

	static function signal(value:String):TestRunSignal {
		return switch TestRunSignal.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry test-run signal";
		};
	}

	static function registry():SchemaRegistry {
		return require(SchemaRegistry.create(CafeteraSources.schemaHandlers()), "GameCarry schema registry");
	}

	static function bindingDigest(character:String):Digest {
		return switch Digest.create("sha256:" + [for (_ in 0...64) character].join("")) {
			case Ok(value): value;
			case Err(_): throw "invalid GameCarry test-run fixture digest";
		};
	}

	static function cafId(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(id): id;
			case Err(_): throw "invalid GameCarry test-run CafId: " + value;
		};
	}

	static function timestamp(value:String):Rfc3339Timestamp {
		return switch Rfc3339Timestamp.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry test-run timestamp";
		};
	}

	static function provenance():ProvenanceRef {
		return {source: source(), role: provenanceRole(), digest: null};
	}

	static function source():SourceRef {
		return {
			uri: switch CafUri.create("caf://project/caf:gamecarry:project:main/tests/test-run-consumer") {
				case Ok(value): value;
				case Err(_): throw "invalid GameCarry test-run source";
			},
			label: "GameCarry test-run consumer conformance"
		};
	}

	static function provenanceRole():ProvenanceRoleId {
		return switch ProvenanceRoleId.create("caf.provenance.consumer-conformance") {
			case Ok(value): value;
			case Err(_): throw "invalid GameCarry test-run provenance role";
		};
	}

	static function hasCode(diagnostics:Array<Diagnostic>, code:DiagnosticCode):Bool {
		for (diagnostic in diagnostics)
			if (diagnostic.code.toString() == code.toString())
				return true;
		return false;
	}

	static function diagnosticSummary(diagnostics:Array<Diagnostic>):String {
		return diagnostics.map(diagnostic -> diagnostic.code.toString() + ":" + diagnostic.message).join("|");
	}

	static function require<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnosticSummary(diagnostics);
		};
	}
}
