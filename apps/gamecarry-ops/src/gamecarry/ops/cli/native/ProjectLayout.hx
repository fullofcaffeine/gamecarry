package gamecarry.ops.cli.native;

import js.Node;
import js.node.Fs;
import js.node.Path;
import gamecarry.ops.cli.native.NodeNative.NativeFs;

typedef ProjectLayoutPaths = {
	final projectRoot:String;
	final stateRoot:String;
	final bindingPath:String;
}

/** Discovers native paths without making them durable semantic identity. **/
class ProjectLayout {
	public static function resolve():ProjectLayoutPaths {
		final projectRootOverride = Node.process.env.get("GAMECARRY_PROJECT_ROOT");
		final projectRoot = projectRootOverride == null ? discover(Node.process.cwd()) : requireProject(Path.resolve(projectRootOverride));
		final stateOverride = Node.process.env.get("CAFOPS_STATE_ROOT");
		final requestedStateRoot = stateOverride == null ? Path.join(projectRoot, ".caf") : Path.resolve(stateOverride);
		final stateRoot = requireSafeAbsolute(requestedStateRoot, projectRoot);
		final bindingsRoot = Path.join(stateRoot, "bindings");
		final bindingPath = Path.join(bindingsRoot, "devbox-target.json");
		requireManagedDirectory(stateRoot, "state root");
		requireManagedDirectory(bindingsRoot, "bindings directory");
		requireManagedFile(bindingPath, "devbox binding");
		return {
			projectRoot: projectRoot,
			stateRoot: stateRoot,
			bindingPath: bindingPath
		};
	}

	static function discover(start:String):String {
		var current = Path.resolve(start);
		for (_ in 0...16) {
			if (isProject(current))
				return NativeFs.realpathSync(current);
			final parent = Path.dirname(current);
			if (parent == current)
				break;
			current = parent;
		}
		throw "cafops could not locate the GameCarry source root";
	}

	static function requireProject(candidate:String):String {
		if (!isProject(candidate))
			throw "GAMECARRY_PROJECT_ROOT does not name a GameCarry source root";
		return NativeFs.realpathSync(candidate);
	}

	static function isProject(candidate:String):Bool {
		return NativeFs.existsSync(Path.join(candidate, "package.json"))
			&& NativeFs.existsSync(Path.join(candidate, "caf", "Workspace.hx"))
			&& NativeFs.existsSync(Path.join(candidate, "bootstrap", "bootstrap.lock"));
	}

	static function requireSafeAbsolute(candidate:String, projectRoot:String):String {
		if (!Path.isAbsolute(candidate) || candidate == Path.parse(candidate).root || candidate == projectRoot) {
			throw "CAFOPS_STATE_ROOT must be a dedicated absolute directory";
		}
		final authorityRoot = containingRoot(candidate, projectRoot);
		if (authorityRoot == null) {
			throw "CAFOPS_STATE_ROOT must stay inside the project or a disposable test directory";
		}
		requireNoSymbolicComponents(authorityRoot, candidate);
		final canonicalAuthority = NativeFs.realpathSync(authorityRoot);
		final canonicalCandidate = canonicalizeCandidate(authorityRoot, candidate);
		if (!isContained(canonicalAuthority, canonicalCandidate)) {
			throw "CAFOPS_STATE_ROOT resolves outside its admitted directory";
		}
		final projectStateRoot = Path.join(projectRoot, ".caf");
		final isProjectState = canonicalCandidate == projectStateRoot || isContained(projectStateRoot, canonicalCandidate);
		if (!isProjectState && pathsOverlap(projectRoot, canonicalCandidate)) {
			throw "CAFOPS_STATE_ROOT must not overlap the GameCarry source root";
		}
		return canonicalCandidate;
	}

	/** Canonicalizes the existing prefix and preserves a missing safe tail. **/
	static function canonicalizeCandidate(authorityRoot:String, candidate:String):String {
		var existing = candidate;
		final missing = new Array<String>();
		while (!NativeFs.existsSync(existing)) {
			if (existing == authorityRoot)
				throw "CAFOPS_STATE_ROOT has no canonical admitted ancestor";
			missing.unshift(Path.basename(existing));
			existing = Path.dirname(existing);
		}
		if (!Fs.lstatSync(existing).isDirectory() && missing.length > 0)
			throw "CAFOPS_STATE_ROOT must traverse only ordinary directories";
		var canonical = NativeFs.realpathSync(existing);
		for (component in missing)
			canonical = Path.join(canonical, component);
		return Path.resolve(canonical);
	}

	static function containingRoot(candidate:String, projectRoot:String):Null<String> {
		final projectStateRoot = Path.join(projectRoot, ".caf");
		if (candidate == projectStateRoot || isContained(projectStateRoot, candidate))
			return projectRoot;
		if (candidate == projectRoot || isContained(projectRoot, candidate))
			return null;
		for (root in ["/tmp", "/private/tmp", "/var/folders"]) {
			if (NativeFs.existsSync(root) && isContained(root, candidate))
				return root;
		}
		return null;
	}

	static function isContained(root:String, candidate:String):Bool {
		return candidate != root && StringTools.startsWith(candidate, root + Path.sep);
	}

	static function pathsOverlap(left:String, right:String):Bool {
		return left == right || isContained(left, right) || isContained(right, left);
	}

	/** Rejects an existing symbolic-link component below the admitted root. **/
	static function requireNoSymbolicComponents(root:String, candidate:String):Void {
		var current = root;
		for (component in Path.relative(root, candidate).split(Path.sep)) {
			current = Path.join(current, component);
			if (NativeFs.existsSync(current)) {
				if (Fs.lstatSync(current).isSymbolicLink())
					throw "CAFOPS_STATE_ROOT must not traverse a symbolic link";
				if (current != candidate && !Fs.lstatSync(current).isDirectory())
					throw "CAFOPS_STATE_ROOT must traverse only ordinary directories";
				continue;
			}
			var danglingLink = false;
			try {
				danglingLink = Fs.lstatSync(current).isSymbolicLink();
			} catch (_:haxe.Exception) {}
			if (danglingLink)
				throw "CAFOPS_STATE_ROOT must not traverse a symbolic link";
			return;
		}
	}

	static function requireManagedDirectory(path:String, label:String):Void {
		if (!NativeFs.existsSync(path))
			return;
		if (Fs.lstatSync(path).isSymbolicLink() || !Fs.lstatSync(path).isDirectory()) {
			throw "Cafops " + label + " must be an ordinary directory";
		}
	}

	static function requireManagedFile(path:String, label:String):Void {
		if (!NativeFs.existsSync(path))
			return;
		if (Fs.lstatSync(path).isSymbolicLink() || !Fs.lstatSync(path).isFile() || Fs.lstatSync(path).nlink != 1) {
			throw "Cafops " + label + " must be one ordinary unlinked file";
		}
	}
}
