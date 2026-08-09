package gamecarry.ops.generate;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Ordering.compareDiagnostics;
import caf.protocol.Ordering.compareStrings;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EmptyRelease;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntryDigestMismatch;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntryKindRejected;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntryLimitExceeded;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntryPathCollision;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntryPathRejected;
import gamecarry.ops.generate.GenerationDiagnosticCodes.EntrySizeExceeded;
import gamecarry.ops.generate.GenerationSupport.copied;
import gamecarry.ops.generate.GenerationSupport.digestBytes;
import haxe.ds.List;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.zip.Entry;
import haxe.zip.Writer;

/**
	Builds a deterministic, store-only ZIP from explicitly supplied regular files.

	The generator never walks a filesystem. Its strict ASCII relative-path model
	closes traversal, Unicode-normalization, case-alias, and archive-entry-kind
	ambiguities before bytes are written.
**/
class StaticReleaseGenerator {
	public static inline final ManifestPath = "release-manifest.json";
	public static inline final MaxEntries = 4096;
	public static inline final MaxEntryBytes = 64 * 1024 * 1024;
	public static inline final MaxReleaseBytes = 256 * 1024 * 1024;

	public static function build(inputs:Array<ReleaseEntryInput>):Outcome<StaticReleaseBundle, Array<Diagnostic>> {
		final diagnostics:Array<Diagnostic> = [];
		if (inputs.length == 0) {
			diagnostics.push(DiagnosticTools.errorCode(EmptyRelease, "static release needs at least one regular file"));
		}
		if (inputs.length > MaxEntries) {
			diagnostics.push(DiagnosticTools.errorCode(EntryLimitExceeded, "static release exceeds the bounded entry count"));
		}

		final admitted:Array<{input:ReleaseEntryInput, digest:caf.protocol.Digest}> = [];
		final portablePaths:Array<String> = [];
		var totalBytes = 0;
		var totalSizeExceeded = false;
		for (input in inputs) {
			validatePath(input.path, diagnostics);
			if (input.kind != ReleaseEntryKind.File) {
				diagnostics.push(DiagnosticTools.errorCode(EntryKindRejected,
					"static release entry is not a regular file: " + input.path));
			}
			if (input.bytes.length > MaxEntryBytes) {
				diagnostics.push(DiagnosticTools.errorCode(EntrySizeExceeded, "static release entry exceeds the byte limit: " + input.path));
			}
			if (input.bytes.length > MaxReleaseBytes - totalBytes) {
				totalSizeExceeded = true;
			} else {
				totalBytes += input.bytes.length;
			}
			final actual = digestBytes(input.bytes);
			if (actual.toString() != input.expectedDigest.toString()) {
				diagnostics.push(DiagnosticTools.errorCode(EntryDigestMismatch,
					"static release entry bytes do not match the expected digest: " + input.path));
			}
			final portable = input.path.toLowerCase();
			if (portablePaths.indexOf(portable) >= 0) {
				diagnostics.push(DiagnosticTools.errorCode(EntryPathCollision,
					"static release entries collide under portable path identity: " + input.path));
			} else {
				portablePaths.push(portable);
			}
			admitted.push({input: input, digest: actual});
		}
		if (totalSizeExceeded) {
			diagnostics.push(DiagnosticTools.errorCode(EntrySizeExceeded, "static release exceeds the total byte limit"));
		}
		if (diagnostics.length > 0) {
			diagnostics.sort(compareDiagnostics);
			return Err(diagnostics);
		}

		admitted.sort((left, right) -> compareStrings(left.input.path, right.input.path));
		final manifestEntries:Array<ReleaseManifestEntry> = [
			for (entry in admitted) {
				path: entry.input.path,
				byteLength: entry.input.bytes.length,
				digest: entry.digest,
				mediaType: entry.input.mediaType
			}
		];
		final manifestBytes = switch CanonicalJsonCodec.stringifyDocument(manifestWire(manifestEntries)) {
			case Ok(json): Bytes.ofString(json);
			case Err(errors): return Err(errors);
		}
		final archiveBytes = writeArchive(admitted, manifestBytes);
		return Ok({
			entries: manifestEntries,
			manifestBytes: copied(manifestBytes),
			manifestDigest: digestBytes(manifestBytes),
			archiveBytes: copied(archiveBytes),
			archiveDigest: digestBytes(archiveBytes)
		});
	}

	static function validatePath(path:String, diagnostics:Array<Diagnostic>):Void {
		var rejected = path.length == 0 || path.length > 512 || path == ManifestPath || StringTools.startsWith(path, "/")
			|| StringTools.endsWith(path, "/") || path.indexOf("\\") >= 0 || path.indexOf(":") >= 0;
		final segments = path.split("/");
		for (segment in segments) {
			if (segment.length == 0
				|| segment.length > 255
				|| segment == "."
				|| segment == ".."
				|| StringTools.endsWith(segment, ".")
				|| !~/^[A-Za-z0-9._-]+$/.match(segment)
				|| isReservedPortableSegment(segment)) {
				rejected = true;
			}
		}
		for (index in 0...path.length) {
			final code = path.charCodeAt(index);
			if (code == null || code < 0x20 || code > 0x7e) {
				rejected = true;
			}
		}
		if (rejected) {
			diagnostics.push(DiagnosticTools.errorCode(EntryPathRejected, "static release entry path is unsafe: " + path));
		}
	}

	static function isReservedPortableSegment(value:String):Bool {
		final lower = value.toLowerCase();
		final dot = lower.indexOf(".");
		final base = dot < 0 ? lower : lower.substr(0, dot);
		return switch base {
			case "con" | "prn" | "aux" | "nul": true;
			case _ if (~/^(?:com|lpt)[1-9]$/.match(base)): true;
			case _: false;
		}
	}

	static function manifestWire(entries:Array<ReleaseManifestEntry>):WireValue {
		return ObjectValue([
			field("entries", ArrayValue([
				for (entry in entries)
					ObjectValue([
						field("byteLength", NumberValue(Std.string(entry.byteLength))),
						field("digest", StringValue(entry.digest.toString())),
						field("mediaType", StringValue(entry.mediaType.toString())),
						field("path", StringValue(entry.path))
					])
			])),
			field("schema", ObjectValue([
				field("id", StringValue("gamecarry.ops.static-release-manifest")),
				field("version", NumberValue("1"))
			]))
		]);
	}

	static function writeArchive(entries:Array<{input:ReleaseEntryInput, digest:caf.protocol.Digest}>, manifestBytes:Bytes):Bytes {
		final zipEntries = new List<Entry>();
		for (entry in entries) {
			zipEntries.add(zipEntry(entry.input.path, entry.input.bytes));
		}
		zipEntries.add(zipEntry(ManifestPath, manifestBytes));
		final output = new BytesOutput();
		new Writer(output).write(zipEntries);
		return output.getBytes();
	}

	static function zipEntry(path:String, bytes:Bytes):Entry {
		return {
			fileName: path,
			fileSize: bytes.length,
			fileTime: new Date(1980, 0, 1, 0, 0, 0),
			compressed: false,
			dataSize: bytes.length,
			data: copied(bytes),
			crc32: null
		};
	}
}
