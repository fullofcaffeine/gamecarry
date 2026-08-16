# GameCarry cloud application service

## Why

The RPC adapter can authenticate a caller and check one operation permission. It
cannot decide whether that caller owns a specific archive or whether a provider
reported a durable deletion. Those decisions belong to product application code.

This package owns that application seam. It has no Hono, tRPC, database SDK,
object-store SDK, credential, or archive-byte dependency.

## What

`GameCarryCloudService` implements the two current metadata operations:

- catalogue only verified records scoped to the authenticated account;
- inspect archive ownership before a delete mutation;
- reject a stale expected manifest digest before mutation;
- bind deletion to the account, archive, digest, idempotency key, and request;
- return the same receipt for an exact completed retry;
- reject an idempotency key reused with different input; and
- keep cancellation and uncertain provider outcomes separate from success.

`CloudArchiveStore` is a provider-neutral metadata port. A native adapter must
scope reads to `accountId`. Its delete method must atomically enforce the
expected digest and idempotency command. The port carries metadata and durable
observations only. Archive bytes use the separate scoped transfer design in
[ADR 0010](../../docs/decisions/0010-optional-cloud-service-and-browser-companion.md).

The initial test adapter is in memory and has no production authority. A later
`apps/cloud-api` composition must supply reviewed database and object-store
adapters plus explicit quota, retention, and evidence settings.

## How to test it

From the repository root:

```sh
pnpm --filter @gamecarry/cloud-service-hx test
```

The test proves account-scoped catalogue reads, cross-account denial before a
delete mutation, expected-digest conflicts, idempotent receipts, idempotency
conflicts, cancellation before storage work, and closed public errors.
