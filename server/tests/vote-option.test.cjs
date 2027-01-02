const assert = require('node:assert/strict');
const test = require('node:test');
const { isOptionIndex } = require('../utils/vote-option.cjs');

test('accepts only non-negative integer option indexes', () => {
  assert.equal(isOptionIndex(0), true);
  assert.equal(isOptionIndex(1), true);
  for (const value of [undefined, null, '1', -1, 0.5, NaN, Infinity, true]) {
    assert.equal(isOptionIndex(value), false);
  }
});
