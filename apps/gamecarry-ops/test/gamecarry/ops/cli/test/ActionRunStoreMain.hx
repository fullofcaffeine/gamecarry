package gamecarry.ops.cli.test;

import caf.protocol.ActionEvent;
import caf.protocol.WireValue;
import caf.system.artifact_store.ArtifactStoreInput;
import gamecarry.ops.cli.action.ActionClaimDisposition;
import gamecarry.ops.cli.action.ActionRunStore;
import gamecarry.ops.test.ActionTestSupport;
import js.node.Fs;
import js.node.Path;

/** Runtime proof for exclusive claims and immutable action-run evidence. **/
class ActionRunStoreMain {
	static function main():Void {
		final arguments = Sys.args();
		if (arguments.length != 1) {
			throw "action-run store proof needs one disposable state root";
		}
		final fixture = ActionTestSupport.fixture();
		final store = new ActionRunStore(arguments[0]);
		if (store.claim(fixture.attempt) != ActionClaimDisposition.NewAttempt) {
			throw "first idempotency claim must admit one new attempt";
		}
		if (store.claim(fixture.attempt) != ActionClaimDisposition.RecoveryRequired) {
			throw "claim without terminal evidence must require recovery instead of a retry";
		}
		final event = fixture.events[0];
		final unsafeEvent:ActionEvent = {
			id: event.id,
			requestId: event.requestId,
			runId: event.runId,
			action: event.action,
			sequence: event.sequence,
			kind: event.kind,
			observedAt: event.observedAt,
			details: WireValue.StringValue("token=must-not-persist"),
			artifactIds: event.artifactIds,
			diagnostics: event.diagnostics,
			provenance: event.provenance
		};
		expectFailure(() -> {
			store.appendEvent(fixture.attempt, unsafeEvent);
		}, "secret-like action event");
		if (!store.appendEvent(fixture.attempt, fixture.events[0]) || store.appendEvent(fixture.attempt, fixture.events[0])) {
			throw "append-only event publication must be exact and idempotent";
		}
		final unsafeArtifact:ArtifactStoreInput = {
			artifact: fixture.artifacts[0].artifact,
			bytes: haxe.io.Bytes.ofString('{"secret=":"must-not-persist"}')
		};
		expectFailure(() -> {
			store.persistArtifact(fixture.attempt, unsafeArtifact);
		}, "secret-like action artifact");
		if (!store.persistArtifact(fixture.attempt, fixture.artifacts[0])
			|| store.persistArtifact(fixture.attempt, fixture.artifacts[0])) {
			throw "content-addressed artifact publication must be exact and idempotent";
		}
		final runsRoot = Path.join(arguments[0], "runs");
		final runNames = Fs.readdirSync(runsRoot);
		if (runNames.length != 1) throw "one action claim must create one run directory";
		final runRoot = Path.join(runsRoot, runNames[0]);
		final extraEventPath = Path.join(runRoot, "event-00000002.json");
		Fs.writeFileSync(extraEventPath, "{}\n");
		expectFailure(() -> {
			store.commit(fixture.attempt, fixture.events, fixture.receipt, fixture.artifacts);
		}, "unaccounted action event");
		Fs.unlinkSync(extraEventPath);
		if (!store.commit(fixture.attempt, fixture.events, fixture.receipt, fixture.artifacts)) {
			throw "first terminal evidence publication must create the record";
		}
		final terminalPath = Path.join(runRoot, "terminal.json");
		final terminalBytes = Fs.readFileSync(terminalPath);
		Fs.writeFileSync(terminalPath, "{}\n");
		expectFailure(() -> {
			store.claim(fixture.attempt);
		}, "corrupt terminal evidence");
		Fs.writeFileSync(terminalPath, terminalBytes);
		if (!store.terminalExists(fixture.attempt)
			|| store.claim(fixture.attempt) != ActionClaimDisposition.AlreadyTerminal
			|| store.commit(fixture.attempt, fixture.events, fixture.receipt, fixture.artifacts)) {
			throw "terminal retries must reuse immutable evidence without another effect";
		}
		Sys.print('{"claim":"new-attempt","interruptedRetry":"recovery-required","terminalRetry":"already-terminal","eventCount":${fixture.events.length},"artifactCount":${fixture.artifacts.length}}');
	}

	static function expectFailure(operation:Void->Void, label:String):Void {
		var failed = false;
		try {
			operation();
		} catch (_:haxe.Exception) {
			failed = true;
		}
		if (!failed) throw label + " should fail before durable publication";
	}
}
