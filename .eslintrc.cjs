module.exports = {
  root: true,
  env: { es2022: true },
  parserOptions: { ecmaVersion: 'latest' },
  rules: {
    'no-dupe-keys': 'error',
    'no-unreachable': 'error',
    'no-unsafe-finally': 'error'
  },
  overrides: [
    { files: ['server/**/*'], env: { node: true } },
    {
      files: ['client/src/**/*'],
      env: { browser: true },
      parserOptions: { sourceType: 'module', ecmaFeatures: { jsx: true } },
      plugins: ['react', 'react-hooks'],
      rules: {
        'react/jsx-no-duplicate-props': 'error',
        'react-hooks/rules-of-hooks': 'error'
      }
    }
  ]
};
