import {
  createTRPCClient,
  createTRPCUntypedClient,
  httpBatchLink,
} from '@trpc/client';

import type { HxRpcTransport } from '../src-gen/gamecarry/hxrpc/proof/HxRpcTransport.js';
import type { AppRouter } from './app-router.js';
import { app } from './hono-app.js';

const links = [
  httpBatchLink<AppRouter>({
    url: 'http://gamecarry.local/trpc',
    fetch: async (input, init) => {
      const request =
        input instanceof Request
          ? input
          : new Request(input, init as RequestInit);
      return app.fetch(request);
    },
  }),
];

/** Native TypeScript consumers retain tRPC's complete inferred router client. */
export const nativeClient = createTRPCClient<AppRouter>({ links });

/**
 * Haxe's typed client uses tRPC's path-based runtime behind one narrow seam.
 * ArchiveClient validates every result before returning it to trusted code.
 */
export const haxeTransport: HxRpcTransport = createTRPCUntypedClient<AppRouter>(
  {
    links,
  },
);
