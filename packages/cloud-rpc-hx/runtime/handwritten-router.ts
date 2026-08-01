import { initTRPC } from '@trpc/server';

export interface HandwrittenContext {
  readonly requestId: string;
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

const archive = t.router({
  catalog: t.procedure.input(parseString).query(({ ctx, input }) => ({
    value: input,
    requestId: ctx.requestId,
  })),
  delete: t.procedure.input(parseInt).mutation(({ ctx, input }) => ({
    accepted: input > 0,
    requestId: ctx.requestId,
  })),
});

export const handwrittenRouter = t.router({ archive });
export type HandwrittenRouter = typeof handwrittenRouter;
