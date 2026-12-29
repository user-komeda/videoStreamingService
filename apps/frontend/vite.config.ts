import path from 'node:path'

import { reactRouter } from '@react-router/dev/vite'
import tailwindcss from '@tailwindcss/vite'
import { visualizer } from 'rollup-plugin-visualizer'
import { defineConfig } from 'vitest/config'

export default defineConfig({
  plugins: [
    tailwindcss(),
    !process.env.VITEST && reactRouter(),
    !process.env.VITEST &&
      process.env.ANALYZE === 'true' &&
      visualizer({
        filename: 'dist/stats.html',
        open: false,
        gzipSize: true,
        brotliSize: true,
      }),
  ],
  resolve: {
    tsconfigPaths: true,
    alias: {
      '~': path.resolve(import.meta.dirname, './src'),
      src: path.resolve(import.meta.dirname, './src'),
    },
  },
  server: {
    watch: {
      ignored: [
        '**/coverage/**',
        '**/test-results/**',
        '**/playwright-report/**',
        '**/.lighthouseci/**',
        '**/dist/**',
        '**/build/**',
      ],
    },
  },
  test: {
    environment: 'jsdom',
    globals: true,
    projects: [
      {
        extends: true,
        test: {
          name: 'vm-tests',
          pool: 'vmThreads',
          isolate: true,
          include: ['src/**/*.test.{ts,tsx}'],
          exclude: [
            'src/api/client.test.ts',
            'src/server/redis.test.ts',
            'src/components/common/RootErrorBoundary.test.tsx',
          ],
        },
      },
      {
        extends: true,
        test: {
          name: 'compat-tests',
          pool: 'forks',
          isolate: true,
          include: [
            'src/api/client.test.ts',
            'src/server/redis.test.ts',
            'src/components/common/RootErrorBoundary.test.tsx',
          ],
        },
      },
    ],
    coverage: {
      provider: 'v8',
      include: ['src/**'],
      exclude: [
        'src/api/generated/**',
        'src/components/ui/**',
        'src/**/types/**',
        '**/*.test.{ts,tsx}',
        '**/__tests__/**',
      ],
      thresholds: {
        statements: 100,
        branches: 100,
        functions: 100,
        lines: 100,
      },
    },
  },
})
