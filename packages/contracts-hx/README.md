# GameCarry core contracts

This package is GameCarry's typed thin waist: the small set of values shared by
the CLI, future desktop/mobile shells, engine, storage providers, and plugins.
It deliberately contains no Electron, Expo, game-specific path, or cloud SDK
types. Those details belong in adapters around these contracts.

## What is versioned

The package defines eight top-level JSON contracts:

- `Artifact`
- `Installation`
- `CapabilityReport`
- `BackupPlan`
- `RestorePlan`
- `OperationReceipt`
- `BundleManifest`
- `PluginManifest`

Every value has an explicit `formatVersion`, such as:

```json
{
  "formatVersion": "gamecarry.artifact@1",
  "id": "artifact-1"
}
```

The text before `@` identifies the contract. The first number after `@` is the
major version. A missing minor version means minor zero, so `@1` and `@1.0`
belong to the same major line.

Most readers accept later minor versions such as `@1.7`, validate every field
they understand, and ignore unknown extension fields. That lets a newer producer
add optional information without breaking an older reader. Readers reject `@2`
until code explicitly implements major version 2; accepting it speculatively
could make old code misinterpret changed semantics.

`PluginManifest` is intentionally stricter because its fields request future
host operations. Its operational objects reject unknown keys, while
non-operational forward data has one explicit home: the namespaced `extensions`
object. This prevents a misspelling such as `incldue` from silently disabling an
include rule. See [the plugin manifest guide](../../docs/PLUGIN_MANIFEST.md).

## Decoding is explicit

Parsing JSON only proves that the text is syntactically valid. It does not prove
that a field called `available` is a boolean or that a byte count is safe.
Callers therefore use a contract-specific decoder:

```haxe
switch ContractCodec.artifact(json) {
  case Decoded(artifact):
    trace(artifact.displayName);
  case Rejected(error):
    trace(error.toString());
}
```

Genes emits a correspondingly typed TypeScript API:

```ts
const result: ContractDecodeResult<Artifact> = ContractCodec.artifact(json);
```

Malformed known fields produce a structured `ContractDecodeError` with a stable
code and JSON path. The decoder does not silently fill missing values, coerce
`"true"` to `true`, or accept a JSON number where the wire contract requires a
large integer string.

## Large byte counts are strings on the wire

JavaScript numbers cannot exactly represent every 64-bit integer. Serialized
sizes therefore use canonical unsigned base-10 text:

```json
{ "sizeBytes": "9007199254740993" }
```

Values such as `9007199254740993`, `-1`, `01`, or `1.5` supplied as JSON numbers
or non-canonical strings are rejected. Domain code may convert validated text to
`Int64` or another exact internal representation later.

## Plugin manifests are an executable security contract

`ContractCodec.pluginManifest` delegates to the dedicated `PluginManifestCodec`.
In addition to version and shape, it validates the closed capability vocabulary,
logical-root references, built-in transforms, platform restore targets, and
contained path/glob rules. Rejections identify the exact JSON path:

```text
plugin.path.traversal at $.artifactRules[0].includes[0]:
Paths may not contain empty, current-directory, or parent-directory segments.
```

The public generated TypeScript uses literal unions and exposes extension data
as `Readonly<Record<string, unknown>>`, not `any`. A consumer must validate an
extension payload before using it.

## What the other codecs do not claim

The other codecs validate version and structural shape. They do not yet claim
that a digest is cryptographically correct, an operation is authorized, or a
timestamp is chronologically sensible. The plugin codec now validates manifest
path syntax and declared capability relationships, but execution-time
containment still belongs to the planner and capability adapters that possess
real host-granted handles.

## Validation

`test/fixtures/contracts.json` contains four data-driven cases for every
top-level contract:

- valid version 1;
- malformed known field;
- forward minor version with an unknown extension field;
- unknown major version.

The plugin suite also executes the accepted and malicious examples under
`examples/plugins/` and checks exact diagnostic codes and JSON paths for
traversal, absolute paths, root-wide globs, dangling roots, unknown fields,
unknown capabilities, executable transforms, and invalid extension namespaces.

Run the Haxe-authored suite through Genes and strict TypeScript with:

```sh
pnpm --filter @gamecarry/contracts-hx test
```
