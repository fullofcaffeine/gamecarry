import { initTRPC } from '@trpc/server';

import {
  listArchives,
  parseListArchivesInput,
  parseRenameArchiveInput,
  renameArchive,
} from '../src-gen/index.js';
import { HxRpcValidationError } from '../src-gen/gamecarry/hxrpc/proof/HxRpcValidationError.js';

/**
 * This file owns only tRPC composition. Payloads, validation, and handlers are
 * Haxe-authored and imported as ordinary typed TypeScript functions.
 */
const t = initTRPC.create({
  errorFormatter({ shape, error }) {
    const cause = error.cause;
    return {
      ...shape,
      data: {
        ...shape.data,
        hxrpc:
          cause instanceof HxRpcValidationError
            ? { code: cause.code, path: cause.path }
            : null,
      },
    };
  },
});

export const appRouter = t.router({
  archives: t.router({
    list: t.procedure
      .input(parseListArchivesInput)
      .query(({ input }) => listArchives(input)),
    rename: t.procedure
      .input(parseRenameArchiveInput)
      .mutation(({ input }) => renameArchive(input)),
  }),
});

/** Genuine tRPC router inference for native TypeScript consumers. */
export type AppRouter = typeof appRouter;
