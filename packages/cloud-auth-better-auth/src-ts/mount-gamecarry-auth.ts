import type { Hono } from 'hono';

import type {
  BetterAuthHostRuntime,
  GameCarryBetterAuthHost,
} from './gamecarry-better-auth-host.js';

/** Mounts only Better Auth's official GET/POST Fetch handler surface. */
export function mountGameCarryAuth<TAuth extends BetterAuthHostRuntime>(
  app: Hono,
  host: GameCarryBetterAuthHost<TAuth>,
): void {
  app.on(['GET', 'POST'], '/api/auth/*', (context) =>
    host.handler(context.req.raw),
  );
}
