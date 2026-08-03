import type {
  BetterAuthHostRuntime,
  GameCarryAuthenticationResult,
  GameCarryBetterAuthHost,
} from '../src-ts/gamecarry-better-auth-host.js';

export function authenticateWithRuntimeMode<
  TAuth extends BetterAuthHostRuntime,
>(
  host: GameCarryBetterAuthHost<TAuth>,
  request: Request,
  mode: string,
): Promise<GameCarryAuthenticationResult>;
