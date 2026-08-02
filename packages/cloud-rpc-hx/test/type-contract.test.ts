import { createTRPCClient, httpLink } from '@trpc/client';

import {
  createProofClient,
  createProofRouter,
  handleProofFetch,
  queryProofClient,
} from '../ts-gen/index.js';
import type { AppRouter } from '../runtime/app-router.js';

const client = createTRPCClient<AppRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});

async function compileOnly(): Promise<void> {
  const catalog = await client.archive.catalog.query('verified');
  const deletion = await client.archive.delete.mutate(7);

  const catalogValue: string = catalog;
  const deletionAccepted: boolean = deletion;
  void catalogValue;
  void deletionAccepted;

  // @ts-expect-error catalog is a query, not a mutation.
  await client.archive.catalog.mutate('verified');

  // @ts-expect-error delete is a mutation, not a query.
  await client.archive.delete.query(7);

  // @ts-expect-error catalog accepts a string input.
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
  // boundary. Product Haxe schemas will validate it before application use.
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
