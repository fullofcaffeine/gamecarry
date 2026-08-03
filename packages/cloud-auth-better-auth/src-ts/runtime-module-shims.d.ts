/**
 * Better Auth's cross-runtime option type references these optional databases.
 * This Node-only adapter does not use either runtime, so the declarations make
 * only the imported nominal names available without installing conflicting
 * global Bun or Cloudflare worker libraries.
 */
declare module 'bun:sqlite' {
  export class Database {}
}

declare module '@cloudflare/workers-types' {
  export interface D1Database {}
}

/** Better Fetch exposes this host timer name in its public declarations. */
type Timer = ReturnType<typeof setTimeout>;
