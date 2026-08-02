import { createTRPCClient, httpLink } from '@trpc/client';

import { CatalogInputRpcSchema } from '../classic-gen/gamecarry/cloud/rpc/schema/CatalogInputRpcSchema.js';
import type { DeleteArchiveReceipt } from '../classic-gen/gamecarry/contracts/cloud/DeleteArchiveReceipt.js';
import { createProofRouter } from '../classic-gen/index.js';

type ClassicAppRouter = ReturnType<typeof createProofRouter>;

const client = createTRPCClient<ClassicAppRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});

async function compileOnly(): Promise<void> {
  const catalog = await client.archive.catalog.query('classic');
  const deletion = await client.archive.delete.mutate(3);

  const value: string = catalog.value;
  const accepted: boolean = deletion.accepted;
  void value;
  void accepted;

  // @ts-expect-error classic declarations preserve the string query input.
  await client.archive.catalog.query(42);

  // @ts-expect-error classic declarations preserve query versus mutation.
  await client.archive.delete.query(3);
}

void compileOnly;

CatalogInputRpcSchema.instance.encode({ cursor: null, limit: 25 });

// @ts-expect-error classic declarations retain CatalogInput's numeric limit.
CatalogInputRpcSchema.instance.encode({ cursor: null, limit: '25' });

// @ts-expect-error classic declarations retain the exact receipt major.
const unsupportedReceiptVersion: DeleteArchiveReceipt['formatVersion'] =
  'gamecarry.archive-delete-receipt@2';
void unsupportedReceiptVersion;
