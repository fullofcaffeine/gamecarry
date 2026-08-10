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

The deterministic test transport has no network or credential authority. A later
opt-in sandbox check will use an app-folder Dropbox application. Desktop and
mobile authorization will use OAuth code flow with PKCE and refresh tokens.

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

## Deliberate limits

- The package contains no app key, token, account ID, local path, or URL.
- The first implementation uses sequential upload sessions.
- An interrupted native request resolves as `Interrupted`. The current shared
  storage port does not expose a caller-owned cancellation token.
- The live sandbox check is opt-in and cannot make ordinary tests depend on a
  personal Dropbox account.
- Google Drive and GameCarry Cloud remain separate adapters.

## Opt-in sandbox outline

1. Create a Dropbox app with app-folder access and the three listed scopes.
2. Complete OAuth code flow with PKCE and request offline access.
3. Store the refresh token in the desktop or mobile secure host store.
4. Implement `DropboxTransport` with validated SDK responses.
5. Run the shared provider suite in an empty test folder.
6. Remove the test objects and revoke the test authorization.

Do not put the app key, refresh token, account ID, or SDK response in a fixture,
command argument, log, generated file, or test receipt.
