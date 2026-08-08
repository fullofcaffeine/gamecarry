import type {
  BetterAuthHostRuntime,
  GameCarryBetterAuthHost,
} from '../src-ts/gamecarry-better-auth-host.js';

export function constructWithRuntimeMode<TAuth extends BetterAuthHostRuntime>(
  auth: TAuth,
  mode: string,
): GameCarryBetterAuthHost<TAuth>;
