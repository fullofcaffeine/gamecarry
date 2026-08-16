import type {
  BetterAuthHostRuntime,
  CredentialMode,
  GameCarryAuthenticationResult,
  GameCarryBetterAuthHostOptions,
} from '@gamecarry/cloud-auth-better-auth';

declare const runtime: BetterAuthHostRuntime;
declare const result: GameCarryAuthenticationResult;
declare const structuralForgery: {
  isAnonymous(): boolean;
  isAuthenticated(): boolean;
  rejectionCode(): string | null;
  principalId(): string | null;
};

const mode: CredentialMode = 'browser-cookie';
const options: GameCarryBetterAuthHostOptions = {
  credentialMode: mode,
  maxAuthenticationAgeMs: 60_000,
};

// @ts-expect-error The public credential vocabulary is closed.
const invalidMode: CredentialMode = 'cookie';

// @ts-expect-error exactOptionalPropertyTypes rejects an explicit undefined.
const invalidOptions: GameCarryBetterAuthHostOptions = {
  credentialMode: mode,
  maxAuthenticationAgeMs: 60_000,
  now: undefined,
};

// @ts-expect-error Authentication results are nominal, not structural data.
const forgedResult: GameCarryAuthenticationResult = structuralForgery;

void runtime;
void result;
void result.authenticationSnapshot();
void mode;
void options;
void invalidMode;
void invalidOptions;
void forgedResult;
