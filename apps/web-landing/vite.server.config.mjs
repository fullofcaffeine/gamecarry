import { defineConfig } from 'vite';

export default defineConfig({
  build: {
    ssr: 'src-gen/server/index.tsx',
    outDir: 'dist-server',
    sourcemap: true,
    rollupOptions: {
      output: {
        entryFileNames: 'prerender.js',
      },
    },
  },
  esbuild: {
    jsx: 'automatic',
    jsxImportSource: 'react',
  },
});
