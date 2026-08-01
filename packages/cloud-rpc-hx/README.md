# GameCarry cloud RPC type proof

## Why

Before GameCarry implements cloud procedures, this package proves the critical
compatibility seam: one Haxe source can construct a real nested tRPC router,
export a genuine module-level factory, preserve native TypeScript client
inference, and retain the same exact router type in classic JavaScript
declarations.

This is not the reusable `hxrpc` framework and it does not contain product
schemas, authentication, archive policy, or an independent protocol.

## What

The fixture contains one synthetic string query and one synthetic integer
mutation beneath `archive`. Their only purpose is to exercise:

- `initTRPC.context<RpcContext>()` through the public runtime;
- exact public `TRPCQueryProcedure`, `TRPCMutationProcedure`, and
  `TRPCBuiltRouter` projections;
- a direct Haxe-authored `createProofRouter` module function;
- native `createTRPCClient<AppRouter>` query/mutation inference;
- classic ESM JavaScript plus exact generated declarations; and
- runtime parity with a small handwritten tRPC router.

Every runtime input enters as `genes.ts.Unknown` and is narrowed before a
resolver receives it. The real bounded product schemas belong to the next PR.

## How to run it

From the repository root:

```sh
pnpm test:rpc
```

Both generated profiles must use public tRPC imports and must not contain
`AnyRouter`, broad `Dynamic`/`any`, private tRPC imports, batching, or a private
protocol.

## Precommitted performance gates

The later convergence PR compares the completed two-procedure adapter with the
same handwritten runtime. Before observing that implementation, the project
adopts these Oracle-recommended limits:

- warm in-process p95 overhead: no more than the larger of 10% or 0.5 ms;
- retained heap over 10,000 calls: no more than the larger of 10% or 2 MiB;
- proof-specific generated adapter source: at most 25 KiB, excluding tRPC and
  shared contract codecs; and
- cold compile time: no more than 15% above the same package without router
  generation on the same stable runner.

PR0 enforces the source-size limit and records the handwritten baseline. The
runtime, heap, and compile-time comparisons become blocking in the convergence
PR after the real schemas, server, client, and host exist.
