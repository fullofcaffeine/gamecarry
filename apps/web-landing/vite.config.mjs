import tailwindcss from '@tailwindcss/vite';
import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { defineConfig } from 'vite';

function canonicalDirectoryRoutes() {
  let sourceRoot;
  let releaseRoot;

  const install = (root) => (server) => {
    server.middlewares.use((request, response, next) => {
      if (request.method !== 'GET' && request.method !== 'HEAD') return next();

      const url = new URL(request.url ?? '/', 'http://gamecarry.local');
      const relativePath = decodeURIComponent(url.pathname).replace(/^\/+/, '');
      if (
        relativePath.length === 0 ||
        relativePath.endsWith('/') ||
        relativePath.includes('..') ||
        !existsSync(resolve(root, relativePath, 'index.html'))
      ) {
        return next();
      }

      response.statusCode = 308;
      response.setHeader('Location', `${url.pathname}/${url.search}`);
      response.end();
    });
  };

  return {
    name: 'gamecarry:canonical-directory-routes',
    configResolved(config) {
      sourceRoot = config.root;
      releaseRoot = resolve(config.root, config.build.outDir);
    },
    configureServer(server) {
      install(sourceRoot)(server);
    },
    configurePreviewServer(server) {
      install(releaseRoot)(server);
    },
  };
}

export default defineConfig({
  root: '.site',
  appType: 'mpa',
  plugins: [canonicalDirectoryRoutes(), tailwindcss()],
  build: {
    outDir: '../dist',
    emptyOutDir: true,
    sourcemap: true,
    rollupOptions: {
      input: {
        home: resolve('.site/index.html'),
        download: resolve('.site/download/index.html'),
      },
    },
  },
  esbuild: {
    jsx: 'automatic',
    jsxImportSource: 'react',
  },
});
