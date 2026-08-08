import { GameCarryBetterAuthHost } from '../src-ts/gamecarry-better-auth-host.js';

/**
 * Constructs the public host exactly as an untyped JavaScript consumer can.
 *
 * The paired declaration keeps the TypeScript test itself strict while this
 * runtime fixture proves that an unknown fixed mode fails at composition.
 */
export function constructWithRuntimeMode(auth, mode) {
  return new GameCarryBetterAuthHost(auth, {
    credentialMode: mode,
    maxAuthenticationAgeMs: 60_000,
  });
}
