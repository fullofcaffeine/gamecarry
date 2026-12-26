/** The accepted limit: at most 15 percent above the package without a router. */
export const COMPILE_TIME_LIMIT = 1.15;

/**
 * Compares the fastest sample of each side.
 *
 * Other work on a shared computer can only make a compile slower. The fastest
 * sample therefore contains the least noise. A median moves when several
 * samples of one side meet a busy moment, and that failed unrelated changes.
 */
export function compareCompileTimes({ generated, baseline }) {
  if (generated.length === 0 || generated.length !== baseline.length) {
    throw new Error('compile time comparison needs equal, non-empty samples');
  }
  if (![...generated, ...baseline].every((ms) => ms > 0 && ms < Infinity)) {
    throw new Error('compile time samples must be positive and finite');
  }
  const generatedMs = Math.min(...generated);
  const baselineMs = Math.min(...baseline);
  return {
    generatedMs,
    baselineMs,
    withinLimit: generatedMs <= baselineMs * COMPILE_TIME_LIMIT,
  };
}
