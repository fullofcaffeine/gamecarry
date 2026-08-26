# Declarative plugin manifest v1

GameCarry plugins describe game data; they do not execute code. A manifest can
say “find save directories under this granted game-data root” or “restore this
artifact with the built-in direct-copy mechanism.” It cannot run JavaScript,
shell commands, native libraries, or arbitrary network requests.

This distinction is the main safety property of the plugin system. A manifest
may come from a reviewed built-in package, a catalog, a local developer, or an
LLM-generated candidate. Parsing its JSON must never grant authority by itself.

The executable v1 contract is defined by:

- [`PluginManifest.hx`](../packages/contracts-hx/src/gamecarry/contracts/PluginManifest.hx),
  the typed wire shape;
- [`PluginManifestCodec.hx`](../packages/contracts-hx/src/gamecarry/contracts/PluginManifestCodec.hx),
  the fail-closed decoder and semantic checks;
- [`minimal-synthetic.json`](../packages/contracts-hx/examples/plugins/minimal-synthetic.json),
  an accepted, redistributable example; and
- [`rejected-traversal.json`](../packages/contracts-hx/examples/plugins/rejected-traversal.json),
  a malicious example with an exact expected rejection.

## What the manifest describes

| Section               | Meaning                                                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `game`                | Stable game identity, display name, publisher, and known editions.                                                        |
| `engineCompatibility` | The oldest compatible GameCarry engine and the newest understood major line.                                              |
| `capabilities`        | Closed list of host operations the plugin may ask the planner to use.                                                     |
| `installations`       | Platform/edition detectors and the logical roots they may resolve.                                                        |
| `artifactRules`       | Contained include/exclude patterns, artifact kind, grouping, sensitivity, transforms, restore targets, and preconditions. |
| `extensions`          | Namespaced, non-operational metadata that GameCarry preserves but does not treat as behavior.                             |

The Haxe source is strongly typed:

```haxe
typedef RestoreTarget = {
  final platform:String;
  final rootId:String;
  final relativePath:String;
  final mechanism:RestoreMechanism;
  final conflictPolicy:ConflictPolicy;
}
```

Genes emits a correspondingly narrow TypeScript contract:

```ts
export type RestoreTarget = {
  platform: string;
  rootId: string;
  relativePath: string;
  mechanism:
    | 'directCopy'
    | 'merge'
    | 'nativeImport'
    | 'guidedExternalFlow'
    | 'installRecipe'
    | 'unsupported';
  conflictPolicy: 'reject' | 'replaceAtomically' | 'merge';
};
```

The literal unions are documentation and a compiler check. The Haxe decoder is
still the runtime authority for untrusted JSON.

## Capabilities are requests, not ambient permission

Every host operation uses a closed string vocabulary. Examples include:

- `known_folder.resolve`;
- `environment.read_named`;
- `package.detect`;
- `process.detect`;
- `filesystem.enumerate` and `filesystem.read`;
- `filesystem.write` and `filesystem.atomic_replace`;
- safe archive, JSON, hash, document, external-file, and cloud operations.

There is deliberately no `shell.exec`, arbitrary dynamic import, unrestricted
network access, or “run this native function” capability.

Declaring a capability does not perform or authorize the operation. It tells the
planner which request it can consider. A version-2 authority plan then names
each logical requirement and exact effect. Trusted host code binds those
requests only after approval. See
[`PLUGIN_AUTHORITY_PLANS.md`](PLUGIN_AUTHORITY_PLANS.md).

The decoder checks relationships immediately. For example:

- a `knownFolder` locator requires `known_folder.resolve`;
- artifact discovery requires `filesystem.enumerate` and `filesystem.read`;
- a writable restore target requires `filesystem.write`;
- `replaceAtomically` requires `filesystem.atomic_replace`;
- `processAbsent` requires `process.detect`; and
- `jsonFieldEquals` requires `json.read` and `json.query`;
- `zipProjection` requires `archive.zip`; and
- `jsonCanonical` requires `json.read`.

A missing declaration is rejected where it is needed rather than being silently
added.

## Locators resolve logical roots

A manifest never supplies an ambient absolute path. It names a host-resolved
source and a relative path:

```json
{
  "id": "game-data",
  "locator": {
    "kind": "knownFolder",
    "name": "roamingAppData",
    "relativePath": "SyntheticGame"
  }
}
```

The host decides what `roamingAppData` means on the current machine and returns
a capability-scoped logical root. Artifact and restore rules refer to the stable
`game-data` ID, not to a user-specific path.

V1 supports three locator families:

- `knownFolder`: an OS-known directory selected by a reviewed name;
- `environment`: one named environment value that the host allowlist permits;
- `package`: an installed package identity resolved by the platform adapter.

Each `name` must exist in a trusted host-fact catalog. The initial catalog
contains only the `roamingAppData` known-folder ID. The environment and package
catalogs are empty. A plugin cannot supply an environment-variable name,
package-manager expression, process pattern, path, or command as a substitute.

Literal absolute paths are intentionally absent.

## Contained path and glob rules

All paths use forward slashes and are relative to a declared logical root. The
decoder rejects:

- POSIX absolute paths such as `/Users/owner`;
- drive paths such as `C:/Users/owner`;
- UNC paths;
- backslash separators;
- empty, `.` or `..` segments;
- NUL bytes;
- Windows device aliases such as `CON`;
- alternate data-stream syntax such as `data:stream`;
- segments with a trailing dot or space;
- glob syntax in fields that require literal paths; and
- include patterns that select the entire granted root (`*`, `**`, or `**/*`).

An include must begin with a literal directory. `saves/*` is allowed; `*/saves`
is rejected. A wildcard must be one complete segment. `**` is valid only as the
final segment. Thus, `saves/*.dat` and `saves/**/current` are rejected.
Exclusions may use a wildcard prefix because excluding more data does not grant
a read. They still use the same whole-segment grammar and cannot name an
absolute or traversing path. A root-wide exclusion remains invalid because it
would make the rule empty and hide an authoring error.

`PluginMatcherGrammar` owns these matcher rules. The manifest and generated
authority-plan codecs call the same parser, so the meaning cannot drift between
the two contract stages.

The malicious example contains:

```json
"includes": ["../../Users/**"]
```

It fails with:

```text
plugin.path.traversal at $.artifactRules[0].includes[0]
```

Here “source-located” means the stable JSON path identifies the exact authored
field and array entry. The current decoder does not report byte offsets or
line/column coordinates because Haxe's standard JSON parser does not retain
them. Editors can map the path to their own syntax tree without depending on an
engine-specific parser message.

## Unknown fields and forward compatibility

Operational objects are closed. An unknown key fails with `plugin.field.unknown`
at its exact JSON path. This catches mistakes such as:

```json
{ "incldue": ["saves/*"] }
```

Ignoring that typo would be dangerous: the author could believe a rule exists
while the engine runs a different plan.

Forward-compatible metadata belongs under `extensions`:

```json
"extensions": {
  "studio.example.catalog": {
    "author": "Example Studio"
  }
}
```

Extension keys must be lowercase namespaced identifiers. Their values are
preserved as `Readonly<Record<string, unknown>>` in generated TypeScript.
GameCarry never interprets them as capabilities, locators, transforms,
preconditions, or restore behavior. A consumer that understands an extension
must validate its payload through a separate contract.

This policy allows a forward minor manifest such as `gamecarry.plugin@1.7`
without allowing an older engine to guess the meaning of new operational keys.
An unknown major version remains a hard failure.

## Synthetic fixture harness

The engine includes a product-neutral fixture harness for plugin authors. It
accepts a manifest plus a small synthetic directory tree and process state. It
then runs the real manifest decoder, planner, and candidate projector without
reading the host machine.

The harness returns canonical plans, candidate data, and a stable dry-run
report. Every report says `executed: false`. It also lists the observations and
terminal receipts that a future native run must produce. This list is a
checklist only. It is not a receipt, host evidence, approval, or filesystem
authority.

For example, a manifest rule named `saves` creates the effect ID
`enumerate:saves`. A `processAbsent` condition for `synthetic-game` creates
`observe:synthetic-game`. The fixture supplies facts for those exact IDs:

```haxe
final result = runPluginFixture({
  manifestJson: pluginJson,
  platform: Windows,
  installationId: "windows-release",
  minimumContainment: NativeHandleRelativeStrict,
  limits: limits,
  executionId: "fixture-run-1",
  treeSnapshots: [{
    effectId: "enumerate:saves",
    entries: [
      {kind: Directory, pathSegments: ["saves"]},
      {kind: RegularFile, pathSegments: ["saves", "slot.dat"], sizeBytes: "7"}
    ]
  }],
  processSnapshots: [{
    effectId: "observe:synthetic-game",
    state: Absent
  }]
});
```

The completed report can contain `candidateCount: 1`, but it still contains
`executed: false`. The count describes the supplied fixture. It does not
describe a live machine.

The TypeScript request, report, and artifact properties are read-only. The
nested candidate inventory keeps its existing contract type. JavaScript can
forge or mutate structural objects, so callers must not use a shape as proof
that code ran. Use the canonical bytes and digest when a test compares fixture
identity.

Game-specific fixtures stay in the package that owns the game. The reusable
harness contains no game names, paths, or provider rules.

Run `pnpm --filter @gamecarry/engine-hx test` from the repository root. This one
command checks the schema, path rules, golden report, generated TypeScript,
classic JavaScript, and cold/warm compiler output.

## Built-in transformations only

V1 transformations are a closed allowlist:

- `identity`;
- `zipProjection`; and
- `jsonCanonical`.

These names select reviewed engine implementations. A value such as
`javascript`, a file path, or a command is rejected. Future procedural support
must be designed as a separate capability boundary; downloaded plugin JSON will
not become executable by adding a new string here.

## Decoding and diagnostics

Call the existing contract entry point; it delegates to the strict plugin codec:

```haxe
switch ContractCodec.pluginManifest(json) {
  case Decoded(manifest):
    trace('Validated ${manifest.id}');
  case Rejected(error):
    trace('${error.code} at ${error.path}: ${error.message}');
}
```

Malformed syntax, version mismatches, wrong field types, unknown keys,
duplicates, invalid references, missing capabilities, unsafe paths, and unknown
vocabulary all return a stable `ContractDecodeError`. The decoder does not
coerce values or continue with a partial manifest.

## What this slice does not do

This contract validates what a plugin is allowed to declare. It does not:

- scan a real installation;
- open or write files;
- grant host capabilities;
- prove that a detected process identity is authentic;
- execute transforms;
- compile a backup or restore plan;
- assign a plugin trust level; or
- package/sign a `.gcp` archive.

Those operations require later planners and adapters. Keeping them out of the
decoder makes this security boundary small enough to audit and prevents a valid
JSON file from being mistaken for permission to touch the host.

## Validation

Run the Haxe-authored fixtures through Genes and strict TypeScript:

```sh
pnpm test:contracts
```

The suite covers the accepted and malicious example files plus exact negative
controls for traversal, absolute paths, root-wide globs, unknown operational
keys, unknown capabilities, executable transforms, dangling roots, missing
capabilities, and invalid extension namespaces.
