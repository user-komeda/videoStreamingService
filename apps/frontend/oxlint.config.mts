import { createRequire } from 'node:module'
import { defineConfig, type OxlintConfig, type OxlintOverride } from 'oxlint'

const require = createRequire(import.meta.url)
const migrationConfig =
  require('./.oxlint.migration-nursery-candidate.json') as OxlintConfig

const jsPlugins = [
  { name: 'import-x-js', specifier: 'eslint-plugin-import-x' },
  { name: 'react-js', specifier: 'eslint-plugin-react' },
  'eslint-plugin-turbo',
  '@tanstack/eslint-plugin-query',
  'eslint-plugin-testing-library',
  'eslint-plugin-no-relative-import-paths',
  'eslint-plugin-unused-imports',
]

const unavailablePluginNamespaces = new Set([
  '@babel',
  '@html-eslint',
  '@stylistic',
  '@vitest',
  'babel',
  'flowtype',
  'ft-flow',
  'html',
  'standard',
])

const activeOverrides: OxlintOverride[] = (migrationConfig.overrides ?? []).map(
  (override) => ({
    ...override,
    rules: Object.fromEntries(
      Object.entries(override.rules ?? {}).filter(([ruleId, setting]) => {
        const severity = Array.isArray(setting) ? setting[0] : setting
        const namespace = ruleId.split('/')[0]
        const isDisabled = severity === 'off' || severity === 0
        return (
          !isDisabled ||
          (!unavailablePluginNamespaces.has(namespace) &&
            ruleId !== 'jsx-a11y/control-has-associated-label')
        )
      }),
    ),
    jsPlugins,
  }),
)

export default defineConfig({
  ...migrationConfig,
  plugins: ['import'],
  jsPlugins,
  settings: {
    'import-x/extensions': [
      '.ts',
      '.tsx',
      '.cts',
      '.mts',
      '.js',
      '.jsx',
      '.cjs',
      '.mjs',
    ],
    'import-x/external-module-folders': ['node_modules', 'node_modules/@types'],
    'import-x/parsers': {
      '@typescript-eslint/parser': ['.ts', '.tsx', '.cts', '.mts'],
    },
    'import-x/resolver': {
      typescript: true,
    },
    'import-x/internal-regex': '^~/',
    react: {
      version: '19.3.1',
    },
  },
  overrides: [
    ...activeOverrides,
    {
      files: ['**/*.{ts,tsx,js}'],
      rules: {
        '@tanstack/query/no-void-query-fn': 'off',
        'import-x-js/no-unresolved': 'error',
        'import-x-js/order': [
          'error',
          {
            groups: [
              'builtin',
              'external',
              'internal',
              'sibling',
              'index',
              'type',
            ],
            alphabetize: { order: 'asc', caseInsensitive: false },
            pathGroups: [
              {
                pattern: '{react,react-dom/**,react-router,react-router/**}',
                group: 'builtin',
                position: 'before',
              },
            ],
            pathGroupsExcludedImportTypes: ['builtin'],
            'newlines-between': 'always',
          },
        ],
        'react-js/jsx-uses-vars': 'error',
        'react-js/no-deprecated': 'error',
      },
      jsPlugins,
    },
  ],
})
