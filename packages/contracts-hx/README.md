# GameCarry core contracts

This package is GameCarry's typed thin waist: the small set of values shared by
the CLI, future desktop/mobile shells, engine, storage providers, and plugins.
It deliberately contains no Electron, Expo, game-specific path, or cloud SDK
types. Those details belong in adapters around these contracts.

## What is versioned

The package retains seven historical version-1 JSON contracts:

- `Artifact`
- `Installation`
- `CapabilityReport`
- `BackupPlan`
- `RestorePlan`
- `OperationReceipt`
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

The complete `.gpb` manifest uses `gamecarry.bundle-manifest@2`. Version 1 was
an incomplete prototype. It did not record raw-to-portable links, exclusions,
compatibility choices, or separate receipt stages. See
[the bundle format guide](../../docs/BUNDLE_FORMAT.md).

`PluginManifest` is intentionally stricter because its fields request future
host operations. Its operational objects reject unknown keys, while
non-operational forward data has one explicit home: the namespaced `extensions`
object. This prevents a misspelling such as `incldue` from silently disabling an
include rule. See [the plugin manifest guide](../../docs/PLUGIN_MANIFEST.md).

Operational backup and restore use separate exact version-2 authority plans.
These plans name logical requirements and exact effects. They do not contain a
native path or a live permission. Their decoder rejects later minor versions and
all unknown fields. See
[the authority-plan guide](../../docs/PLUGIN_AUTHORITY_PLANS.md).

The package also owns `gamecarry.discovery-definition@1`,
`gamecarry.tree-observation@1`, and `gamecarry.process-observation@1`.

The definition freezes product interpretation and process expectations. The
observation records contain tree membership or one reviewed process state. All
three use strict fields and deterministic digests.

See [the tree-observation guide](../../docs/TREE_OBSERVATIONS.md) and
[the process-observation guide](../../docs/PROCESS_OBSERVATIONS.md).

## Cloud metadata contracts

The `gamecarry.contracts.cloud` package adds the small wire records used by the
cloud RPC proof:

- catalog input, archive metadata, and a bounded catalog page;
- deletion input with an expected digest and idempotency key;
- a versioned deletion receipt; and
- safe application error, retry, detail, and validation-issue records.

These declarations describe durable data, not network or storage authority. They
contain no Hono, tRPC, provider SDK, access token, filesystem path, or archive
bytes, so the same meaning can later be reused by desktop, mobile, web, and
non-TypeScript adapters.

Important wire values use portable text forms. Digests are lowercase
`sha256:<64 hex digits>`, byte counts are canonical unsigned 64-bit decimal
text, and timestamps are canonical UTC strings. A deletion receipt is not just
an HTTP “OK”: it records the requested archive and digest, the observed digest,
the idempotency key, whether deletion was confirmed, and when the operation
finished. That keeps the application's state truthful when retries,
cancellation, or provider failures make an effect uncertain.

The records themselves provide static Haxe/TypeScript shapes. The explicit
runtime schemas live in `packages/cloud-rpc-hx` because that package owns the
JavaScript `unknown` boundary. Keeping those jobs separate means the durable
contract remains reusable without making contracts depend on tRPC or Genes
runtime details.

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

## Plugin manifests are a declarative security contract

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

## What the codecs do not claim

The version-1 storage codecs validate version and structural shape. They do not
authorize an operation. The plugin manifest codec validates path syntax, trusted
catalog IDs, and declared capability relationships. The version-2 authority-plan
codec also validates exact effect-to-requirement relationships and calculates a
deterministic plan digest.

None of these facts proves that an effect ran or that a native path stayed
contained. Execution-time containment belongs to the trusted binder and host
adapter. The current platform adapters must report `Unsupported` until they can
provide the containment guarantee requested by the plan.

## Validation

`test/fixtures/contracts.json` contains data-driven cases for the seven
historical contracts:

- valid version 1;
- malformed known field;
- forward minor version with an unknown extension field;
- unknown major version.

The plugin suite also executes the accepted and malicious examples under
`examples/plugins/` and checks exact diagnostic codes and JSON paths for
traversal, absolute paths, root-wide globs, dangling roots, unknown fields,
unknown capabilities, executable transforms, and invalid extension namespaces.
The authority-plan suite checks strict TypeScript output, deterministic plan
encoding, exact digests, scope relationships, trusted catalog IDs, and
adversarial path aliases.

The bundle suite has separate fixtures for the version-2 manifest and all three
receipt stages. It checks deterministic bytes, digest separation, path aliases,
cross-references, byte totals, version handling, and caller mutation. Its
lifecycle validator also binds the four records into one digest and timestamp
chain before a consumer treats them as related evidence.

The engine integration suite checks tree and process evidence binding, exact
path bytes, complete-tree invariants, matcher scope, immutable arrays,
TypeScript/classic parity, and cold/warm compiler-server behavior.

Run the Haxe-authored suite through Genes and strict TypeScript with:

```sh
pnpm --filter @gamecarry/contracts-hx test
```
