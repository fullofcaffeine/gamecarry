import type { Buffer } from 'node:buffer';

export type ContainedTreeHelperCloseReason =
  | 'cleanExit'
  | 'consumerFailed'
  | 'outputFailed'
  | 'inputFailed'
  | 'diagnosticLimitExceeded'
  | 'diagnosticFailed'
  | 'spawnFailed'
  | 'helperDiagnostic'
  | 'helperFailed';

export type ContainedTreeHelperWriteProblem = 'closed' | 'writeFailed';

export interface ContainedTreeHelperSession {
  write(
    bytes: Buffer,
    callback: (problem: ContainedTreeHelperWriteProblem | null) => void,
  ): void;
  closeInput(): boolean;
  terminate(): boolean;
}

export declare function startContainedTreeHelper(
  onStdout: (chunk: Buffer) => void,
  onClosed: (reason: ContainedTreeHelperCloseReason) => void,
): ContainedTreeHelperSession;
