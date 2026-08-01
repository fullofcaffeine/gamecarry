import { ArchiveClient } from '../src-gen/gamecarry/hxrpc/proof/ArchiveClient.js';
import type { HxRpcTransport } from '../src-gen/gamecarry/hxrpc/proof/HxRpcTransport.js';
import { nativeClient } from '../runtime/transport.js';

declare const transport: HxRpcTransport;

function compileOnly(): void {
  const haxeClient = new ArchiveClient(transport);

  void nativeClient.archives.list.query({ ownerId: 'owner-demo' });
  void haxeClient.rename({
    ownerId: 'owner-demo',
    archiveId: 'archive-1',
    displayName: 'Portable copy',
  });

  // Native tRPC inference comes from the real AppRouter.
  // @ts-expect-error ownerId is a Haxe-authored string contract.
  void nativeClient.archives.list.query({ ownerId: 42 });

  // The Haxe client facade uses the same Haxe-authored payload shape.
  // @ts-expect-error archiveId is required by RenameArchiveInput.
  void haxeClient.rename({
    ownerId: 'owner-demo',
    displayName: 'Missing archive ID',
  });
}

void compileOnly;
