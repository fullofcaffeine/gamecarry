package gamecarry.ops.cli.devbox;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.ScopeRef;
import caf.protocol.ScopeRefs;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import gamecarry.ops.cli.native.NodeNative.NativeFs;
import haxe.crypto.Sha256;
import js.node.Crypto;
import js.node.Fs;
import js.node.Path;

typedef DevboxBinding = {
	final targetId:CafId;
	final targetFingerprint:Digest;
}

typedef DevboxBindingResult = {
	final binding:DevboxBinding;
	final created:Bool;
}

/** Machine-local pseudonymous target binding; never approval or authentication. **/
class DevboxTargetBinding {
	static inline final Schema = "gamecarry.ops.devbox-target-binding@1";

	public static function load(path:String):DevboxBinding {
		if (!NativeFs.existsSync(path))
			throw "devbox target binding is absent; run: cafops dev setup";
		final bytes = NativeFs.readFileSync(path, "utf8");
		final wire = require(CanonicalJsonCodec.parse(bytes), "devbox target binding is not valid JSON");
		final binding = decode(wire);
		final canonical = require(CanonicalJsonCodec.stringifyDocument(encode(binding)), "devbox target binding cannot be canonicalized");
		if (canonical != bytes)
			throw "devbox target binding is not canonical";
		return binding;
	}

	public static function setup(path:String):DevboxBindingResult {
		if (NativeFs.existsSync(path))
			return {binding: load(path), created: false};
		final fingerprint = digest("sha256:" + Sha256.encode(Crypto.randomBytes(32).toString("hex")));
		final binding:DevboxBinding = {
			targetId: id("caf:gamecarry:devbox-target:" + fingerprint.toString().substr("sha256:".length, 32)),
			targetFingerprint: fingerprint
		};
		final canonical = require(CanonicalJsonCodec.stringifyDocument(encode(binding)), "devbox target binding cannot be encoded");
		final directory = Path.dirname(path);
		NativeFs.mkdirSync(directory, {recursive: true, mode: 448});
		if (Fs.lstatSync(directory).isSymbolicLink()
			|| !Fs.lstatSync(directory).isDirectory()
			|| NativeFs.realpathSync(directory) != directory) {
			throw "devbox binding directory must remain one ordinary canonical directory";
		}
		final candidate = Path.join(directory, ".devbox-target." + js.Node.process.pid + ".candidate");
		NativeFs.writeFileSync(candidate, canonical, {encoding: "utf8", flag: "wx", mode: 384});
		try {
			NativeFs.linkSync(candidate, path);
		} catch (error:haxe.Exception) {
			NativeFs.unlinkSync(candidate);
			if (NativeFs.existsSync(path))
				return {binding: load(path), created: false};
			throw error;
		}
		NativeFs.unlinkSync(candidate);
		return {binding: binding, created: true};
	}

	public static function scope(binding:DevboxBinding):ScopeRef {
		return ScopeRefs.withId("caf.scope.host", binding.targetId);
	}

	static function encode(binding:DevboxBinding):WireValue {
		return ObjectValue([
			field("schema", StringValue(Schema)),
			field("targetFingerprint", StringValue(binding.targetFingerprint.toString())),
			field("targetId", StringValue(binding.targetId.toString()))
		]);
	}

	static function decode(value:WireValue):DevboxBinding {
		return switch value {
			case ObjectValue(fields) if (fields.length == 3):
				final schema = string(fieldValue(fields, "schema"));
				if (schema != Schema)
					throw "devbox target binding schema is not recognized";
				{
					targetId: id(string(fieldValue(fields, "targetId"))),
					targetFingerprint: digest(string(fieldValue(fields, "targetFingerprint")))
				};
			case _: throw "devbox target binding must contain exactly three fields";
		}
	}

	static function string(value:Null<WireValue>):String {
		return switch value {
			case StringValue(raw): raw;
			case _: throw "devbox target binding fields must be text";
		}
	}

	static function id(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "devbox target binding contains an invalid target ID";
		}
	}

	static function digest(value:String):Digest {
		return switch Digest.create(value) {
			case Ok(result): result;
			case Err(_): throw "devbox target binding contains an invalid fingerprint";
		}
	}

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, message:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(_): throw message;
		}
	}
}
