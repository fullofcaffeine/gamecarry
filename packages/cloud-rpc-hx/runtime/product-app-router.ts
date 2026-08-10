import { createGameCarryCloudHandlers } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryCloudHandlers.js';
import { createGameCarryRouter } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import type { GameCarryRpcRuntimeOptions } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';
import type { CloudArchiveStore } from '../ts-gen/gamecarry/cloud/service/CloudArchiveStore.js';
import { GameCarryCloudService } from '../ts-gen/gamecarry/cloud/service/GameCarryCloudService.js';

/**
 * Creates the production router from one concrete metadata-store adapter.
 *
 * The store implements native persistence facts. The Haxe cloud service owns
 * account scoping, object authorization, expected-digest deletion, idempotency
 * outcomes, and truthful receipts. This file adds no product policy.
 */
export function createGameCarryProductRouter(
  store: CloudArchiveStore,
  options: GameCarryRpcRuntimeOptions,
) {
  const service = new GameCarryCloudService(store);
  return createGameCarryRouter(createGameCarryCloudHandlers(service), options);
}

export type GameCarryProductRouter = ReturnType<
  typeof createGameCarryProductRouter
>;
