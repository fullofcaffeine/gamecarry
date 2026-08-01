import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { Hono } from 'hono';

import { appRouter } from './app-router.js';

/** Thin Web-Standards host; it does not own procedure schemas or handlers. */
export const app = new Hono();

app.all('/trpc/*', (context) =>
  fetchRequestHandler({
    endpoint: '/trpc',
    req: context.req.raw,
    router: appRouter,
    createContext: () => ({}),
  }),
);
