const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const { setTimeout: delay } = require('node:timers/promises');
const test = require('node:test');
const mongoose = require('mongoose');

async function waitFor(check, description) {
  let lastError;
  for (let attempt = 0; attempt < 30; attempt++) {
    try {
      await check();
      return;
    } catch (error) {
      lastError = error;
      await delay(1000);
    }
  }
  throw new Error(`Timed out waiting for ${description}`, { cause: lastError });
}

test('creates a poll, persists its tally, and rejects a duplicate vote', async (t) => {
  const uri = process.env.MONGODB_URI;
  assert.ok(uri, 'Set MONGODB_URI to a disposable test database');

  // Confirm MongoDB is ready before launching the application.
  await waitFor(async () => {
    const connection = mongoose.createConnection(uri, { serverSelectionTimeoutMS: 1000 });
    try {
      await connection.asPromise();
      await connection.db.admin().ping();
    } finally {
      await connection.close();
    }
  }, 'MongoDB');

  const port = process.env.TEST_API_PORT || '5001';
  const api = spawn(process.execPath, ['server.js'], {
    cwd: require('node:path').resolve(__dirname, '..'),
    env: { ...process.env, PORT: port },
    stdio: ['ignore', 'inherit', 'inherit']
  });
  const apiClosed = once(api, 'close');
  // Handle an early spawn failure while readiness is still being checked.
  apiClosed.catch(() => {});
  t.after(async () => {
    api.kill();
    await apiClosed;
  });

  const request = (path, options) => fetch(`http://127.0.0.1:${port}${path}`, {
    signal: AbortSignal.timeout(3000),
    ...options
  });
  const post = (path, data, headers = {}) => request(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(data)
  });

  await waitFor(async () => {
    assert.equal(api.exitCode, null, 'API process must remain running');
    const response = await request('/health');
    assert.equal(response.status, 200);
  }, 'the LivePoll API');

  const created = await post('/api/polls', {
    question: 'LivePoll integration test',
    options: ['Yes', 'No']
  });
  assert.equal(created.status, 201, 'Create poll');
  const { pollId } = await created.json();
  assert.ok(pollId, 'Return a poll ID');

  const path = `/api/votes/${pollId}`;
  const headers = { 'X-Fingerprint': 'livepoll-integration-test' };
  const vote = await post(path, { optionIndex: 0 }, headers);
  assert.equal(vote.status, 200, 'Cast a vote');

  const duplicate = await post(path, { optionIndex: 0 }, headers);
  assert.equal(duplicate.status, 403, 'Reject a duplicate vote');

  const saved = await request(`/api/polls/${pollId}`);
  assert.equal(saved.status, 200, 'Read the saved poll');
  const poll = await saved.json();
  assert.deepEqual(poll.options.map(option => option.votes), [1, 0]);
});
