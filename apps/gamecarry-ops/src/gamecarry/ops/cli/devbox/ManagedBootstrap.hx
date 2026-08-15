package gamecarry.ops.cli.devbox;

import caf.protocol.Digest;
import gamecarry.ops.cli.native.NodeNative.NativeFs;
import gamecarry.ops.devbox.GameCarryDevboxSelections;
import haxe.crypto.Sha256;
import js.Node;
import js.node.Crypto;
import js.node.Fs;
import js.node.Os;
import js.node.Path;

/** Proves the running Node belongs to the exact admitted stage-zero release. **/
class ManagedBootstrap {
	public static function runningNodeMatches(platform:String, architecture:String, bundleSha256:String, nodeExecutableDigest:Digest):Bool {
		try {
			final root = installRoot();
			final nodeDirectory = Path.join(root, "versions", "node-v" + GameCarryDevboxSelections.NodeVersion + "-" + platform + "-" + architecture);
			final bundleDirectory = Path.join(root, "versions", "cafops-bootstrap-" + bundleSha256);
			final releaseId = "node-"
				+ GameCarryDevboxSelections.NodeVersion
				+ "-"
				+ platform
				+ "-"
				+ architecture
				+ "-bundle-"
				+ bundleSha256.substr(0, 16)
				+ "-launcher-v2";
			final releaseDirectory = Path.join(root, "releases", releaseId);
			final nodePath = Path.join(nodeDirectory, "bin", "node");
			final bundlePath = Path.join(bundleDirectory, "cafops-bootstrap.mjs");
			if (!NativeFs.existsSync(nodePath)
				|| !NativeFs.existsSync(bundlePath)
				|| NativeFs.readlinkSync(Path.join(root, "current")) != releaseDirectory
				|| NativeFs.readlinkSync(Path.join(releaseDirectory, "node")) != nodeDirectory
				|| NativeFs.readlinkSync(Path.join(releaseDirectory, "bundle")) != bundleDirectory
				|| NativeFs.realpathSync(nodePath) != NativeFs.realpathSync(Node.process.execPath)
				|| Crypto.createHash("sha256").update(Fs.readFileSync(nodePath)).digest("hex") != nodeExecutableDigest.toString().substr("sha256:".length)
				|| Sha256.encode(NativeFs.readFileSync(bundlePath, "utf8")) != bundleSha256) {
				return false;
			}
			return Node.process.versions.get("node") == GameCarryDevboxSelections.NodeVersion;
		} catch (_:haxe.Exception) {
			return false;
		}
	}

	static function installRoot():String {
		final rootOverride = Node.process.env.get("CAFOPS_BOOTSTRAP_ROOT");
		if (rootOverride != null) return Path.resolve(rootOverride);
		final dataHome = Node.process.env.get("XDG_DATA_HOME");
		return Path.join(dataHome == null ? Path.join(Os.homedir(), ".local", "share") : dataHome, "cafops-bootstrap");
	}
}
