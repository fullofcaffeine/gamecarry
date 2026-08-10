import { initTRPC } from '@trpc/server';

import {
  GameCarryAccessMiddleware,
  GameCarryRouterRuntime,
} from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import { GameCarryProcedureCatalog } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryProcedureCatalog.js';
import type {
  GameCarryAppRouter,
  GameCarryRpcContext,
  GameCarryRpcHandlers,
  GameCarryRpcRuntimeOptions,
} from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';

/**
 * Careful handwritten composition of the same Haxe-owned product contracts.
 *
 * This is a performance baseline, not a second application implementation. It
 * reuses the generated schemas, middleware, handler runner, and error policy.
 * The only handwritten work is the ordinary tRPC router assembly that Genes
 * emits for the production value.
 */
export function createHandwrittenProductRouter(
  handlers: GameCarryRpcHandlers,
  options: GameCarryRpcRuntimeOptions,
): GameCarryAppRouter {
  const t = initTRPC.context<GameCarryRpcContext>().create({
    errorFormatter: (formatterOptions) =>
      GameCarryRouterRuntime.formatError(formatterOptions),
  });
  const catalog = GameCarryProcedureCatalog.catalog();
  const deleteArchive = GameCarryProcedureCatalog.deleteArchive();
  const catalogAccess = GameCarryAccessMiddleware.requires(
    t,
    catalog.id,
    catalog.access,
    options.permissionPolicy,
    options.reportFailure,
  );
  const deleteAccess = GameCarryAccessMiddleware.requires(
    t,
    deleteArchive.id,
    deleteArchive.access,
    options.permissionPolicy,
    options.reportFailure,
  );
  const archive = t.router({
    catalog: t.procedure
      .use(catalogAccess)
      .input(GameCarryRouterRuntime.inputParser(catalog.input))
      .output(GameCarryRouterRuntime.outputParser(catalog.output))
      .query((resolver) =>
        GameCarryRouterRuntime.invoke(
          catalog,
          handlers.catalog,
          {
            ctx: resolver.ctx,
            input: resolver.input,
            signal: resolver.signal,
          },
          resolver.ctx.requestId,
          options.reportFailure,
        ),
      ),
    delete: t.procedure
      .use(deleteAccess)
      .input(GameCarryRouterRuntime.inputParser(deleteArchive.input))
      .output(GameCarryRouterRuntime.outputParser(deleteArchive.output))
      .mutation((resolver) =>
        GameCarryRouterRuntime.invoke(
          deleteArchive,
          handlers.deleteArchive,
          {
            ctx: resolver.ctx,
            input: resolver.input,
            signal: resolver.signal,
          },
          resolver.ctx.requestId,
          options.reportFailure,
        ),
      ),
  });
  return t.router({ archive });
}
