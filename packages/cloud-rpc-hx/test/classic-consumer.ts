import { createTRPCClient, httpLink } from '@trpc/client';

import { CatalogInputRpcSchema } from '../classic-gen/gamecarry/cloud/rpc/schema/CatalogInputRpcSchema.js';
import type { DeleteArchiveReceipt } from '../classic-gen/gamecarry/contracts/cloud/DeleteArchiveReceipt.js';
import {
  createGameCarryRouter,
  createProofRouter,
} from '../classic-gen/index.js';
import type { GameCarryRpcHandlers } from '../classic-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';
import type { PermissionPolicy } from '../classic-gen/gamecarry/auth/PermissionPolicy.js';
import type { GameCarryPermission } from '../classic-gen/gamecarry/auth/gamecarry/GameCarryPermission.js';

type ClassicAppRouter = ReturnType<typeof createProofRouter>;
type ClassicProductRouter = ReturnType<typeof createGameCarryRouter>;

const client = createTRPCClient<ClassicAppRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});
const productClient = createTRPCClient<ClassicProductRouter>({
  links: [httpLink({ url: 'http://127.0.0.1/trpc' })],
});

async function compileOnly(): Promise<void> {
  const catalog = await client.archive.catalog.query('classic');
  const deletion = await client.archive.delete.mutate(3);

  const value: string = catalog;
  const accepted: boolean = deletion;
  void value;
  void accepted;

  // @ts-expect-error classic declarations preserve the string query input.
  await client.archive.catalog.query(42);

  // @ts-expect-error classic declarations preserve query versus mutation.
  await client.archive.delete.query(3);

  const productCatalog = await productClient.archive.catalog.query({
    cursor: null,
    limit: 25,
  });
  const productDeletion = await productClient.archive.delete.mutate({
    archiveId: 'archive-1',
    expectedManifestDigest: `sha256:${'a'.repeat(64)}`,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
  });
  const nextCursor: string | null = productCatalog.nextCursor;
  const deleted: boolean = productDeletion.deleted;
  void nextCursor;
  void deleted;

  // @ts-expect-error the real catalog procedure requires a typed record.
  await productClient.archive.catalog.query('classic');
}

void compileOnly;
declare const handlers: GameCarryRpcHandlers;
declare const permissionPolicy: PermissionPolicy<string, GameCarryPermission>;
createGameCarryRouter(handlers, {
  permissionPolicy,
  reportFailure: () => undefined,
});

CatalogInputRpcSchema.instance.encode({ cursor: null, limit: 25 });

// @ts-expect-error classic declarations retain CatalogInput's numeric limit.
CatalogInputRpcSchema.instance.encode({ cursor: null, limit: '25' });

// @ts-expect-error classic declarations retain the exact receipt major.
const unsupportedReceiptVersion: DeleteArchiveReceipt['formatVersion'] =
  'gamecarry.archive-delete-receipt@2';
void unsupportedReceiptVersion;
