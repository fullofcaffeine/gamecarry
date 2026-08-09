package gamecarry.ops.cli.action;

import caf.protocol.ActionEvent;
import caf.protocol.ArtifactBytes;
import caf.protocol.Outcome;
import caf.protocol.Receipt;
import caf.protocol.json.CanonicalJsonCodec;
import caf.system.artifact_store.ArtifactStoreInput;
import gamecarry.ops.action.BoundedAttemptPlan;
import gamecarry.ops.action.OpsEvidenceValidator;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.node.Buffer;
import js.node.Crypto;
import js.node.Fs;
import js.node.Fs.FsOpenFlag;
import js.node.Path;

/**
	Native immutable store for one bounded action lifecycle.

	An exclusive claim is published before an adapter may run. Exact retries are
	idempotent, while a claim without a terminal record is recovery-required and
	must never trigger a blind second attempt.
**/
class ActionRunStore {
	final root:String;
	final runsRoot:String;
	final artifactsRoot:String;

	public function new(stateRoot:String) {
		root = Path.resolve(stateRoot);
		requireOrdinaryCanonicalDirectory(root, "Cafops state root");
		runsRoot = Path.join(root, "runs");
		artifactsRoot = Path.join(root, "artifacts");
		ensureDirectory(runsRoot);
		ensureDirectory(artifactsRoot);
	}

	public function claim(plan:BoundedAttemptPlan):ActionClaimDisposition {
		final runRoot = ensureRunDirectory(plan);
		final claimPath = Path.join(runRoot, "claim.json");
		final terminalPath = Path.join(runRoot, "terminal.json");
		final expected = canonical(ActionRunWire.claim(plan));
		if (Fs.existsSync(claimPath)) {
			requireExactOrdinaryFile(claimPath, expected, "action claim");
			if (Fs.existsSync(terminalPath)) {
				requireTerminalForPlan(terminalPath, plan);
				return ActionClaimDisposition.AlreadyTerminal;
			}
			return ActionClaimDisposition.RecoveryRequired;
		}
		final created = publishImmutable(claimPath, expected);
		if (!created) {
			requireExactOrdinaryFile(claimPath, expected, "action claim");
			if (Fs.existsSync(terminalPath)) {
				requireTerminalForPlan(terminalPath, plan);
				return ActionClaimDisposition.AlreadyTerminal;
			}
			return ActionClaimDisposition.RecoveryRequired;
		}
		return ActionClaimDisposition.NewAttempt;
	}

	public function appendEvent(plan:BoundedAttemptPlan, event:ActionEvent):Bool {
		final runRoot = requireClaim(plan);
		if (Fs.existsSync(Path.join(runRoot, "terminal.json"))) {
			throw "terminal action evidence is immutable; no later event may be appended";
		}
		if (event.sequence < 1
			|| event.requestId.toString() != plan.action.id.toString()
			|| event.action.id.toString() != plan.action.action.id.toString()
			|| event.action.version != plan.action.action.version) {
			throw "action event does not belong to the claimed action";
		}
		if (OpsEvidenceValidator.validateEventForPlan(plan, event).length > 0) {
			throw "action event failed durable evidence policy";
		}
		for (sequence in 1...event.sequence) {
			if (!Fs.existsSync(eventPath(runRoot, sequence))) {
				throw "action events must be appended in one contiguous sequence";
			}
		}
		return publishImmutable(eventPath(runRoot, event.sequence), canonical(ActionRunWire.event(event)));
	}

	public function persistArtifact(plan:BoundedAttemptPlan, input:ArtifactStoreInput):Bool {
		final runRoot = requireClaim(plan);
		if (Fs.existsSync(Path.join(runRoot, "terminal.json"))) {
			throw "terminal action evidence is immutable; no later artifact may be persisted";
		}
		if (OpsEvidenceValidator.validateArtifactForPlan(plan, input).length > 0) {
			throw "action artifact failed durable evidence policy";
		}
		switch ArtifactBytes.create(input.artifact, input.bytes) {
			case Ok(_):
			case Err(_): throw "artifact bytes do not match the declared digest";
		}
		return publishImmutable(artifactPath(input.artifact.digest), input.bytes);
	}

	public function commit(plan:BoundedAttemptPlan, events:Array<ActionEvent>, receipt:Receipt, artifacts:Array<ArtifactStoreInput>):Bool {
		final runRoot = requireClaim(plan);
		final evidence = switch OpsEvidenceValidator.persist(plan, events, receipt, artifacts) {
			case Ok(value): value;
			case Err(_): throw "terminal evidence failed product and Cafetera validation";
		};
		switch evidence.replay() {
			case Ok(projection):
				if (projection.requestId.toString() != plan.action.id.toString()) {
					throw "terminal evidence belongs to a different action request";
				}
			case Err(_): throw "terminal evidence bundle failed Cafetera replay validation";
		}
		for (event in events) {
			requireExactOrdinaryFile(eventPath(runRoot, event.sequence), canonical(ActionRunWire.event(event)), "append-only action event");
		}
		requireExactRunEntries(runRoot, events, Fs.existsSync(Path.join(runRoot, "terminal.json")));
		for (artifact in artifacts) {
			requireExactOrdinaryFile(artifactPath(artifact.artifact.digest), artifact.bytes, "immutable action artifact");
		}
		return publishImmutable(Path.join(runRoot, "terminal.json"), evidence.recordBytes);
	}

	public function terminalExists(plan:BoundedAttemptPlan):Bool {
		final path = Path.join(runDirectory(plan), "terminal.json");
		if (!Fs.existsSync(path)) {
			return false;
		}
		requireTerminalForPlan(path, plan);
		return true;
	}

	function requireClaim(plan:BoundedAttemptPlan):String {
		final runRoot = runDirectory(plan);
		requireOrdinaryCanonicalDirectory(runRoot, "action run directory");
		requireExactOrdinaryFile(Path.join(runRoot, "claim.json"), canonical(ActionRunWire.claim(plan)), "action claim");
		return runRoot;
	}

	function ensureRunDirectory(plan:BoundedAttemptPlan):String {
		final directory = runDirectory(plan);
		ensureDirectory(directory);
		return directory;
	}

	function runDirectory(plan:BoundedAttemptPlan):String {
		final key = Sha256.encode("gamecarry.ops.run-scope.v1\n" + plan.action.action.id.toString() + "\n"
			+ plan.action.idempotencyKey.toString());
		return Path.join(runsRoot, key);
	}

	function artifactPath(digest:caf.protocol.Digest):String {
		return Path.join(artifactsRoot, digest.toString().substr("sha256:".length));
	}

	static function eventPath(runRoot:String, sequence:Int):String {
		return Path.join(runRoot, "event-" + StringTools.lpad(Std.string(sequence), "0", 8) + ".json");
	}

	static function canonical(value:caf.protocol.WireValue):Bytes {
		return switch CanonicalJsonCodec.stringifyDocument(value) {
			case Ok(json): Bytes.ofString(json);
			case Err(_): throw "action run record could not be encoded canonically";
		};
	}

	static function publishImmutable(path:String, bytes:Bytes):Bool {
		if (Fs.existsSync(path)) {
			requireExactOrdinaryFile(path, bytes, "immutable action record");
			return false;
		}
		final directory = Path.dirname(path);
		requireOrdinaryCanonicalDirectory(directory, "immutable action record directory");
		final candidate = Path.join(directory, ".candidate-" + js.Node.process.pid + "-" + Crypto.randomBytes(16).toString("hex"));
		try {
			writeDurably(candidate, bytes);
		} catch (error:haxe.Exception) {
			removeCandidate(candidate, directory);
			throw error;
		}
		var linkFailure:Null<haxe.Exception> = null;
		try {
			Fs.linkSync(candidate, path);
		} catch (error:haxe.Exception) {
			linkFailure = error;
		}
		if (linkFailure != null) {
			removeCandidate(candidate, directory);
			if (!Fs.existsSync(path)) {
				throw linkFailure;
			}
			requireExactOrdinaryFile(path, bytes, "concurrent immutable action record");
			return false;
		}
		try {
			syncDirectory(directory);
		} catch (error:haxe.Exception) {
			removeCandidate(candidate, directory);
			throw error;
		}
		removeCandidate(candidate, directory);
		requireExactOrdinaryFile(path, bytes, "published immutable action record");
		return true;
	}

	static function removeCandidate(path:String, directory:String):Void {
		if (Fs.existsSync(path)) {
			Fs.unlinkSync(path);
			syncDirectory(directory);
		}
	}

	static function writeDurably(path:String, bytes:Bytes):Void {
		final descriptor = Fs.openSync(path, FsOpenFlag.WriteCheck, 384);
		var failure:Null<haxe.Exception> = null;
		try {
			final buffer = Buffer.hxFromBytes(bytes);
			var written = 0;
			while (written < buffer.length) {
				final next = Fs.writeSync(descriptor, buffer, written, buffer.length - written);
				if (next < 1) throw "durable action record write made no progress";
				written += next;
			}
			Fs.fsyncSync(descriptor);
		} catch (error:haxe.Exception) {
			failure = error;
		}
		try {
			Fs.closeSync(descriptor);
		} catch (error:haxe.Exception) {
			if (failure == null) failure = error;
		}
		if (failure != null) {
			throw failure;
		}
	}

	static function syncDirectory(path:String):Void {
		final descriptor = Fs.openSync(path, FsOpenFlag.Read, 0);
		var failure:Null<haxe.Exception> = null;
		try {
			Fs.fsyncSync(descriptor);
		} catch (error:haxe.Exception) {
			failure = error;
		}
		try {
			Fs.closeSync(descriptor);
		} catch (error:haxe.Exception) {
			if (failure == null) failure = error;
		}
		if (failure != null) {
			throw failure;
		}
	}

	static function ensureDirectory(path:String):Void {
		if (!Fs.existsSync(path)) {
			var creationFailure:Null<haxe.Exception> = null;
			var created = false;
			try {
				Fs.mkdirSync(path, 448);
				created = true;
			} catch (error:haxe.Exception) {
				creationFailure = error;
			}
			if (creationFailure != null && !Fs.existsSync(path)) {
				throw creationFailure;
			}
			if (created) syncDirectory(Path.dirname(path));
		}
		requireOrdinaryCanonicalDirectory(path, "managed action directory");
	}

	static function requireExactRunEntries(runRoot:String, events:Array<ActionEvent>, terminalExists:Bool):Void {
		final expected = ["claim.json"];
		for (index in 0...events.length) {
			if (events[index].sequence != index + 1) {
				throw "terminal evidence events must contain one complete contiguous sequence";
			}
			expected.push(Path.basename(eventPath(runRoot, events[index].sequence)));
		}
		if (terminalExists) expected.push("terminal.json");
		final actual = Fs.readdirSync(runRoot);
		if (actual.length != expected.length) {
			throw "action run directory contains unaccounted evidence entries";
		}
		for (name in expected) if (actual.indexOf(name) < 0) throw "action run directory contains unaccounted evidence entries";
	}

	static function requireTerminalForPlan(path:String, plan:BoundedAttemptPlan):Void {
		requireOrdinaryFile(path, "terminal evidence bundle");
		final bytes = Fs.readFileSync(path).hxToBytes();
		final wire = switch CanonicalJsonCodec.parse(bytes.toString()) {
			case Ok(value): value;
			case Err(_): throw "terminal evidence bundle is not canonical JSON";
		};
		final encoded = canonical(wire);
		if (encoded.compare(bytes) != 0) {
			throw "terminal evidence bundle is not canonical JSON";
		}
		final request = requireObjectField(wire, "request");
		final schema = requireObjectField(wire, "schema");
		final action = requireObjectField(request, "action");
		if (requireStringField(schema, "id") != "caf.evidence.action-run-bundle"
			|| requireNumberField(schema, "version") != "1"
			|| requireStringField(action, "id") != plan.action.action.id.toString()
			|| requireNumberField(action, "version") != Std.string(plan.action.action.version)) {
			throw "terminal evidence bundle has an invalid action-run contract";
		}
		if (requireStringField(request, "id") != plan.action.id.toString()
			|| requireStringField(request, "idempotencyKey") != plan.action.idempotencyKey.toString()) {
			throw "terminal evidence bundle belongs to a different action claim";
		}
	}

	static function requireObjectField(value:caf.protocol.WireValue, name:String):caf.protocol.WireValue {
		return switch value {
			case ObjectValue(fields):
				for (entry in fields) if (entry.name == name) return entry.value;
				throw 'terminal evidence bundle is missing $name';
			case _: throw "terminal evidence bundle has an invalid object shape";
		};
	}

	static function requireStringField(value:caf.protocol.WireValue, name:String):String {
		return switch requireObjectField(value, name) {
			case StringValue(text): text;
			case _: throw 'terminal evidence bundle field $name must be a string';
		};
	}

	static function requireNumberField(value:caf.protocol.WireValue, name:String):String {
		return switch requireObjectField(value, name) {
			case NumberValue(number): number;
			case _: throw 'terminal evidence bundle field $name must be a number';
		};
	}

	static function requireOrdinaryCanonicalDirectory(path:String, label:String):Void {
		if (!Fs.existsSync(path)
			|| Fs.lstatSync(path).isSymbolicLink()
			|| !Fs.lstatSync(path).isDirectory()
			|| Fs.realpathSync(path) != Path.resolve(path)) {
			throw label + " must be one ordinary canonical directory";
		}
	}

	static function requireOrdinaryFile(path:String, label:String):Void {
		if (!Fs.existsSync(path)
			|| Fs.lstatSync(path).isSymbolicLink()
			|| !Fs.lstatSync(path).isFile()
			|| Fs.lstatSync(path).nlink != 1) {
			throw label + " must be one ordinary singly linked file";
		}
	}

	static function requireExactOrdinaryFile(path:String, expected:Bytes, label:String):Void {
		requireOrdinaryFile(path, label);
		final actual = Fs.readFileSync(path).hxToBytes();
		if (actual.compare(expected) != 0) {
			throw label + " conflicts with immutable bytes already stored";
		}
	}
}
