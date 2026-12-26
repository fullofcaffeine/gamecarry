/** The accepted limit: at most 15 percent above the package without a router. */
export const COMPILE_TIME_LIMIT = 1.15;

/**
 * Compares the smallest processor time of each side.
 *
 * Other work on a shared computer can add to a sample, but it cannot remove
 * work from it. The smallest sample therefore contains the least noise. Medians
 * of the time on the clock failed changes that did not touch this package.
 *
 * This finds extra work in every compile. It can miss extra work in only some
 * compiles, so the caller also reports all samples.
 */
export function compareCompileTimes({ generated, baseline }) {
  if (
    !Array.isArray(generated) ||
    !Array.isArray(baseline) ||
    generated.length === 0 ||
    generated.length !== baseline.length
  ) {
    throw new Error('compile time comparison needs equal, non-empty samples');
  }
  if (
    ![...generated, ...baseline].every((ms) => Number.isFinite(ms) && ms > 0)
  ) {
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
