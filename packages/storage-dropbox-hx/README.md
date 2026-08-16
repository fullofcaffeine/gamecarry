# Dropbox storage adapter

This package maps Dropbox file operations to GameCarry's shared
`StorageProvider` contract. It does not own OAuth, credentials, or raw Dropbox
SDK values.

## Why the adapter has a transport interface

Dropbox returns provider-specific response unions and errors. OAuth also gives
the host short-lived access tokens and long-lived refresh tokens. Those values
must not enter the backup engine or its logs.

The trusted desktop or mobile host validates those values first. It then
implements `DropboxTransport` with closed records and error cases. The storage
adapter receives that interface and exposes only logical object references and
stable `StorageError` values.

```text
Dropbox SDK and OAuth
        |
        | validate and redact in the trusted host
        v
DropboxTransport
        |
        | map provider behavior
        v
StorageProvider
```

The deterministic test transport has no network or credential authority.
`DropboxSdkHost` uses the official Dropbox JavaScript SDK 10.44.0 in Node. The
host receives an SDK client that already owns valid OAuth state.

Desktop and mobile composition will use OAuth code flow with PKCE and refresh
tokens. The application secure store owns the refresh token. The storage adapter
does not read or write that token.

The trusted host must request only the Dropbox scopes used by this adapter:
`files.content.read`, `files.content.write`, and `files.metadata.read`. The host
follows every `list_folder` cursor before it returns `listAll()`. It also maps
expired or revoked authorization, rate limits, quota failures, upload offsets,
and content-hash failures into the closed `DropboxFailure` cases.

## Publication and integrity

The adapter uses a Dropbox upload session for each partial bundle. Publication
finishes the session with create-only behavior. It never asks Dropbox to rename
or overwrite a collision.

Dropbox content hashes are useful provider evidence. They do not replace the
bundle manifest's own size and digest checks. The engine validates the complete
download before it calls a bundle verified. The trusted host rejects a Dropbox
content-hash mismatch instead of reporting a clean end of the stream.

The Node host uses the SDK file downloader. That helper writes bounded ranges to
an owner-only temporary directory and verifies the final size and Dropbox
content hash. Haxe receives only chunks of at most 16 MiB. The host removes the
temporary directory when the read session closes.

Dropbox can accept an upload chunk when its response does not reach the caller.
A retry then returns Dropbox's current offset. The host validates that offset,
and the Haxe adapter accepts it only when it equals the exact expected end of
the chunk. This rule prevents a duplicate upload and rejects unrelated offsets.

## Deliberate limits

- No app key, token, account ID, local path, or URL crosses the Haxe transport
  boundary. The Node host owns its machine-local temporary path.
- The first implementation uses sequential upload sessions.
- An aborted SDK request resolves as `Interrupted`. Other network failures use
  the stable provider-failure case and backoff advice.
- The current shared storage port does not expose a caller-owned cancellation
  token.
- The live sandbox check is opt-in and cannot make ordinary tests depend on a
  personal Dropbox account.
- Google Drive and GameCarry Cloud remain separate adapters.

## Offline verification

Run the package test:

```sh
pnpm --filter @gamecarry/storage-dropbox-hx test
```

This command uses the official SDK with a deterministic fake network. It runs
the same storage contract as the in-memory and local-filesystem adapters. It
also checks pagination, SDK error mapping, upload-offset recovery, download hash
rejection, temporary-file cleanup, and strict generated TypeScript.

## Opt-in live sandbox

Use a dedicated Dropbox app with app-folder access. The app folder must be
empty. The command refuses a non-empty folder and does not delete its contents.

1. Request `files.content.read`, `files.content.write`, and
   `files.metadata.read`.
2. Complete the OAuth code flow with PKCE.
3. Put one short-lived sandbox access token in an owner-only file.
4. Run the sandbox command with the absolute path to that file.

```sh
chmod 600 /private/path/dropbox-sandbox-token
GAMECARRY_DROPBOX_SANDBOX=1 \
GAMECARRY_DROPBOX_ACCESS_TOKEN_FILE=/private/path/dropbox-sandbox-token \
pnpm --filter @gamecarry/storage-dropbox-hx test:sandbox
```

The command uploads, resumes, lists, downloads, verifies, and deletes test
objects. It then confirms that the app folder is empty. If cleanup fails, the
command reports an incomplete cleanup without printing provider data.

The sandbox token file is a test-only input. Production composition must use the
platform secure store and refresh-token lifecycle. See the official
[Dropbox OAuth guide](https://developers.dropbox.com/oauth-guide) and
[JavaScript SDK reference](https://dropbox.github.io/dropbox-sdk-js/Dropbox.html).

Do not put an access token, refresh token, account ID, or SDK response in a
fixture, command argument, log, generated file, Bead, or test receipt.
