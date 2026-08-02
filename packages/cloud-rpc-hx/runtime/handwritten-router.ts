import { initTRPC, TRPCError } from '@trpc/server';

export interface HandwrittenContext {
  readonly requestId: string;
  readonly principal: string | null;
}

function parseString(raw: unknown): string {
  if (typeof raw !== 'string') {
    throw new Error('Expected a string');
  }
  return raw;
}

function parseInt(raw: unknown): number {
  if (
    typeof raw !== 'number' ||
    !Number.isInteger(raw) ||
    raw < -2147483648 ||
    raw > 2147483647
  ) {
    throw new Error('Expected a signed 32-bit integer');
  }
  return raw;
}

const t = initTRPC.context<HandwrittenContext>().create();

const authenticated = t.middleware(({ ctx, next }) => {
  if (ctx.principal === null) {
    throw new TRPCError({
      code: 'UNAUTHORIZED',
      message: 'Authentication required',
    });
  }

  return next({
    ctx: {
      requestId: ctx.requestId,
      principal: ctx.principal,
    },
  });
});

const archive = t.router({
  catalog: t.procedure
    .use(authenticated)
    .input(parseString)
    .output(parseString)
    .query(({ ctx, input }) => `${input}:${ctx.requestId}:${ctx.principal}`),
  delete: t.procedure
    .use(authenticated)
    .input(parseInt)
    .output((raw: unknown): boolean => {
      if (typeof raw !== 'boolean') throw new Error('Expected a boolean');
      return raw;
    })
    .mutation(({ input }) => input > 0),
});

export const handwrittenRouter = t.router({ archive });
export type HandwrittenRouter = typeof handwrittenRouter;
