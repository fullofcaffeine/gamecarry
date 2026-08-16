# ADR 0010: Keep GameCarry Cloud optional and give each cloud action one owner

- Status: Accepted
- Date: 2026-08-10
- Decision Bead: `gc-d5s.3.2`
- Adoption Bead: `gc-d5s.3.3.9`

## Why

GameCarry is a local-first product. A user can back up data to local storage,
removable storage, Dropbox, Google Drive, or another supported provider. A paid
GameCarry account must not become a hidden requirement for those workflows.

GameCarry Cloud is an optional storage provider and account service. It needs a
browser companion, but a browser cannot inspect installed games or safely write
to a game's private files. The service must also keep archive metadata separate
from large archive bytes. This separation prevents a JSON API from becoming an
unbounded file-transfer path.

## Decision

The first cloud release has five separate authorities:

| Owner               | Responsibility                                                                                                      | It cannot claim                                                                                       |
| ------------------- | ------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Public landing      | Product information and verified download links                                                                     | Account, archive, backup, or restore authority                                                        |
| Signed-in companion | Profile, subscription/storage display, cloud archive catalogue, deletion requests, receipts, and explicit downloads | Installed-game detection, local backup, local restore, or silent conflict resolution                  |
| Cloud API           | HTTP admission, verified caller facts, product use cases, safe reports, and versioned metadata responses            | That an upload is published, a download is restored, or a provider command succeeded without evidence |
| Metadata store      | Account ownership, archive records, quotas, idempotency records, publication state, and durable receipts            | Possession or validity of object bytes                                                                |
| Object store        | Immutable bundle bytes and short-lived scoped transfer operations                                                   | Account policy, catalogue publication, verification, or restore success                               |

The first implementation uses the proved `archive.catalog` query and
`archive.delete` mutation from ADR 0007. A later transfer slice adds separate
capability endpoints. Archive bytes never travel through tRPC or another JSON
RPC procedure.

## V1 product capabilities

An authenticated user can:

- view a bounded page of their verified, published GameCarry Cloud archives;
- request deletion of the exact archive version that they saw;
- inspect a durable deletion receipt;
- view their profile and subscription/storage status when those contracts land;
- request a short-lived download capability for one owned, published archive;
- download the bundle directly from object storage; and
- let a trusted GameCarry app verify the downloaded size, digest, and bundle
  format before it offers a restore plan.

The first release does not provide:

- browser-side installed-game discovery, backup, restore, or filesystem access;
- automatic world merging or silent conflict resolution;
- live mutation of a published bundle;
- archive bytes inside JSON, tRPC, logs, receipts, or database records;
- account access to local, removable, Dropbox, Google Drive, or other providers;
- a generic `hxrpc` framework or a second private RPC protocol; or
- an optimistic `success` flag that hides an uncertain provider outcome.

## Metadata procedures

### `archive.catalog`

The caller must have a verified principal and `ReadArchiveCatalog` permission.
The application use case queries only records owned by that principal. It
returns published and verified archive metadata. It does not return object-store
keys, provider identifiers, signed URLs, credentials, local paths, or upload
state.

The request has a required nullable cursor and a limit from 1 through 100. A
cursor is opaque to the client. It must be bounded, authenticated, and scoped to
the same account and query ordering. An invalid, expired, or cross-account
cursor fails safely; it does not become a broad database offset.

### `archive.delete`

The caller must have a verified principal and `DeleteArchive` permission. That
permission authorizes the operation class only. The application use case must
also prove that the exact archive belongs to the principal.

The request includes:

- the archive ID;
- the expected manifest digest; and
- an idempotency key.

The expected digest prevents a stale client from deleting replacement data. The
idempotency key binds retries to one account, operation, archive, expected
digest, and result. Reusing the key with different input is a conflict.

A successful receipt is produced only after the metadata store and object-store
adapter report the durable outcome required by the deletion policy. If the
provider result is unknown, the use case returns an uncertain failure and
records reconciliation work. It does not set `deleted` to true.

Deletion removes the user's published access and follows the declared retention
policy. Provider garbage collection can be asynchronous, but the receipt must
say what was observed. Legal hold, billing retention, or recovery retention
requires a later explicit contract; it cannot be inferred from an undeleted
object.

## Archive transfer protocol

Transfer uses short-lived capabilities, not archive-byte RPC calls.

### Upload

1. A trusted app asks for an upload capability with the expected size and
   manifest digest.
2. The cloud use case checks the account, quota, archive identity, and policy.
3. The host creates a capability scoped to one account, one object, one method,
   one maximum size, and one expiry.
4. The app uploads bytes directly to object storage.
5. The app asks to finalize the upload with the observed size and digest.
6. The service observes the committed object and verifies its size and digest.
7. Only then does the metadata transaction publish the archive in the catalogue.

An accepted upload is not a published archive. A provider commit is not content
verification. A timed-out finalization remains unpublished until reconciliation
proves its state.

### Download

1. The caller requests a capability for one owned, published archive.
2. The service checks account access and returns a short-lived read capability.
3. The client downloads bytes directly from object storage.
4. The trusted GameCarry app checks the final size, manifest digest, bundle
   structure, and local restore policy.

A completed browser download is not a restore receipt. The browser companion
must use “downloaded” language and must not claim that a game accepted or
restored the archive.

Capability values are secrets. They stay out of CML, logs, diagnostics,
analytics, receipts, screenshots, and URLs rendered into long-lived pages. A
database ID, object key, provider URL, or archive ID is not a capability.

## Authentication and authorization

The cloud host uses the portable cafauth contract from ADR 0009. A reviewed host
adapter verifies each credential and creates the request principal. Browser
cookies and installed-app credentials use separate host modes. Desktop and
mobile sign-in must use an appropriate Authorization Code with PKCE or device
flow and store refresh credentials behind secure host storage.

Authorization has three distinct checks:

1. Authentication proves who made this request.
2. Permission policy allows one operation class.
3. The application use case proves account ownership of the requested archive.

No check substitutes for another. A role name is not object ownership. A string
that contains an archive ID is not authority.

## Quotas, retention, and publication

Quota decisions use metadata-store facts for the authenticated account. An
upload reservation is bounded by declared bytes and expires. Final publication
uses the observed object size, not only the requested size. Concurrent
reservations and finalization must not let an account exceed its admitted policy
without a recorded reconciliation state.

Catalogue entries refer only to immutable, verified bundle versions. Replacing
an archive creates a new version or identity. It does not silently change the
digest behind a value already shown to a client.

The exact quota sizes, subscription tiers, deletion grace period, provider
retention, and legal requirements remain product configuration. They must be
selected before a production provider is enabled. Until then, the host fails
closed instead of guessing permissive defaults.

## Errors, audit, and privacy

Public errors use the closed Haxe wire contract. They do not include native
errors, stacks, SQL, object-store payloads, credentials, local paths, request
bodies, or malformed handler output. Reports contain stable codes, request IDs,
procedure IDs, and safe phases only.

The service records enough immutable evidence to explain:

- which authenticated account requested the operation;
- which logical archive and immutable digest were in scope;
- which idempotency key and operation ID were used;
- which bounded effect was attempted;
- what durable state was independently observed; and
- whether reconciliation or user action remains necessary.

Logs and receipts use logical identifiers. Provider resource IDs and credential
values stay at the native adapter boundary. Telemetry remains absent by default
until a separate privacy decision defines opt-in, minimization, and retention.

## Offline behavior and clients

Desktop and mobile remain useful when GameCarry Cloud is unavailable. They can
continue local operations and other configured providers. They may cache
previous cloud metadata for display, but they must label it stale and must not
convert it into current deletion, publication, or quota truth.

The signed-in companion is a separate future `apps/web-cloud` composition. It
uses the same Haxe wire records and typed client as desktop and mobile. It does
not import the public landing's authority or turn the landing into an account
application.

## Code ownership

The implementation must keep these seams visible:

- `packages/contracts-hx` owns versioned wire records and stable public errors;
- a focused Haxe cloud-service package owns catalogue/deletion use cases,
  account ownership, idempotency, truthful outcomes, and provider ports;
- `packages/cloud-rpc-hx` adapts those handlers to the official tRPC runtime;
- `apps/cloud-api` owns Hono composition, credential mode, admission, safe
  logging, and concrete persistence adapters;
- `apps/web-cloud` owns the signed-in browser composition when it is built;
- provider adapters own database and object-store SDK facts; and
- desktop/mobile apps own local verification, restore planning, and secure
  credential storage.

Provider-neutral storage and backup behavior must not import account or billing
checks. GameCarry Cloud is one adapter behind the existing storage boundary.

## Ordinary HTTP fallback

If native tRPC inference or the product-local adapter stops meeting ADR 0007,
the service keeps the same Haxe records, schemas, use cases, ports, and security
policy. `apps/cloud-api` can expose ordinary versioned Hono HTTP endpoints and
an OpenAPI description. The fallback changes transport composition only. It does
not create a second set of product contracts or weaken validation.

## Required evidence before production

The adoption work must prove:

- clean TypeScript and classic builds with the same Haxe contracts;
- real application handlers, not the RPC package's deterministic proof handlers;
- authentication, exact permission, and cross-account denial before effects;
- digest conflict and idempotency conflict behavior;
- cancellation, retry, uncertain provider outcome, and reconciliation behavior;
- output validation, safe errors, redacted reports, and secret canaries;
- browser, desktop, and mobile client-contract compatibility;
- archive bytes rejected from RPC and kept in the scoped transfer path;
- local/offline operation remains independent of a GameCarry account; and
- one production composition with explicit quota, retention, provider, and
  evidence-store settings before deployment.

This ADR defines the product boundary. It does not claim that the cloud API,
browser companion, persistence adapters, transfer flow, or production provider
already exists.
