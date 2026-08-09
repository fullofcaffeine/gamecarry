package gamecarry.ops.test;

import caf.protocol.Outcome;
import gamecarry.ops.generate.AnsibleProjection;
import gamecarry.ops.generate.NginxProjection;
import gamecarry.ops.generate.StaticReleaseGenerator;
import gamecarry.ops.test.GenerationTestSupport.entry;
import haxe.crypto.Base64;

/** Test-only byte bridge for optional native preview validation. **/
class GenerationPreviewDumpMain {
	static function main():Void {
		final release = switch StaticReleaseGenerator.build([entry("index.html", "<!doctype html><title>Preview</title>\n", "text/html")]) {
			case Ok(value): value;
			case Err(diagnostics): throw "preview release failed: " + diagnostics.length;
		};
		final nginx = switch NginxProjection.build("gamecarry.f12.co", [{publicPath: "/", releasePath: "index.html"}]) {
			case Ok(value): value;
			case Err(diagnostics): throw "preview nginx failed: " + diagnostics.length;
		};
		Sys.print(haxe.Json.stringify({
			ansible: AnsibleProjection.build().bytes.toString(),
			nginx: nginx.bytes.toString(),
			releaseBase64: Base64.encode(release.archiveBytes),
			releaseDigest: release.archiveDigest.toString()
		}));
	}
}
