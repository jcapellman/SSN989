import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { createStaticServer } from './server.js';

const server = createStaticServer();
let baseUrl;

before(async () => {
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  await new Promise((resolve, reject) => {
    server.close(error => error ? reject(error) : resolve());
  });
});

test('serves the game over HTTP with the expected content type', async () => {
  const response = await fetch(`${baseUrl}/`);
  assert.equal(response.status, 200);
  assert.match(response.headers.get('content-type'), /text\/html/);
  assert.match(await response.text(), /SSN 989/);
});

test('returns 404 for missing files and rejects unsupported methods', async () => {
  assert.equal((await fetch(`${baseUrl}/missing`)).status, 404);
  assert.equal((await fetch(baseUrl, { method: 'POST' })).status, 405);
});

test('does not serve files outside the app directory', async () => {
  const response = await fetch(`${baseUrl}/%2e%2e%2fpackage.json`);
  assert.equal(response.status, 403);
});
