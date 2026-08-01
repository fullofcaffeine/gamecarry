import { createTRPCClient, httpLink } from '@trpc/client';

import type { AppRouter } from '../runtime/app-router.js';

const client = createTRPCClient<AppRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});

async function compileOnly(): Promise<void> {
  const catalog = await client.archive.catalog.query('verified');
  const deletion = await client.archive.delete.mutate(7);

  const catalogValue: string = catalog.value;
  const deletionAccepted: boolean = deletion.accepted;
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
  const wrongOutput: number = catalog.value;
  void wrongOutput;
}

void compileOnly;
