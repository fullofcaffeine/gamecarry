import { createTRPCClient, httpLink } from '@trpc/client';

import {
  createProofClient,
  createProofRouter,
  handleProofFetch,
  queryProofClient,
} from '../ts-gen/index.js';

// This file is intentionally handwritten TypeScript. It is an independent
// consumer of Genes output: Haxe proves the authored API, while this compile-
// only test proves that an ordinary TypeScript user receives the same exact
// tRPC and schema types without a second handwritten contract interface.

import { CatalogInputRpcSchema } from '../ts-gen/gamecarry/cloud/rpc/schema/CatalogInputRpcSchema.js';
import type { CatalogInput } from '../ts-gen/gamecarry/contracts/cloud/CatalogInput.js';
import type { DeleteArchiveReceipt } from '../ts-gen/gamecarry/contracts/cloud/DeleteArchiveReceipt.js';
import type { AppRouter } from '../runtime/app-router.js';

const client = createTRPCClient<AppRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});

async function compileOnly(): Promise<void> {
  const catalog = await client.archive.catalog.query({
    cursor: null,
    limit: 25,
  });
  const deletion = await client.archive.delete.mutate({
    archiveId: 'archive-1',
    expectedManifestDigest: `sha256:${'a'.repeat(64)}`,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
  });

  const catalogValue: CatalogInput['cursor'] = catalog.nextCursor;
  const deletionAccepted: boolean = deletion.deleted;
  void catalogValue;
  void deletionAccepted;

  // @ts-expect-error catalog is a query, not a mutation.
  await client.archive.catalog.mutate({ cursor: null, limit: 25 });

  // @ts-expect-error delete is a mutation, not a query.
  await client.archive.delete.query({
    archiveId: 'archive-1',
    expectedManifestDigest: `sha256:${'a'.repeat(64)}`,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
  });

  // @ts-expect-error catalog accepts the exact CatalogInput record.
  await client.archive.catalog.query({ value: 'verified' });

  // @ts-expect-error the router has no archive.rename procedure.
  await client.archive.rename.mutate('new name');

  // @ts-expect-error catalog output is not a number.
  const wrongOutput: number = catalog;
  void wrongOutput;

  const untypedClient = createProofClient('http://127.0.0.1/trpc');
  const untrusted = await queryProofClient(
    untypedClient,
    'verified',
    new AbortController().signal,
  );
  const stillUnknown: unknown = untrusted;
  void stillUnknown;

  // The official untyped client is intentionally a single audited `unknown`
  // boundary. Haxe schemas must validate it before application use.
  // @ts-expect-error an unvalidated client result is not a trusted string.
  const uncheckedString: string = untrusted;
  void uncheckedString;

  await handleProofFetch(
    createProofRouter(),
    new Request('http://127.0.0.1/trpc/archive.catalog'),
  );

  // @ts-expect-error the Fetch host requires this proof's exact router.
  await handleProofFetch({}, new Request('http://127.0.0.1/trpc'));
}

void compileOnly;

const catalogInput: CatalogInput = { cursor: null, limit: 25 };
CatalogInputRpcSchema.instance.encode(catalogInput);

const receiptVersion: DeleteArchiveReceipt['formatVersion'] =
  'gamecarry.archive-delete-receipt@1';
void receiptVersion;

// @ts-expect-error CatalogInput requires an integer-shaped number, not text.
CatalogInputRpcSchema.instance.encode({ cursor: null, limit: '25' });

// @ts-expect-error v1 declarations do not accept a speculative receipt major.
const unsupportedReceiptVersion: DeleteArchiveReceipt['formatVersion'] =
  'gamecarry.archive-delete-receipt@2';
void unsupportedReceiptVersion;
