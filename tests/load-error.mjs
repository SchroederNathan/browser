import assert from 'node:assert/strict';
import { createServer } from 'node:net';
import { readFileSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

// Reserve a closed localhost port so connecting to it triggers a deterministic NetworkError.
const deadPort = await new Promise((resolve, reject) => {
  const probe = createServer();
  probe.once('error', reject);
  probe.listen(0, '127.0.0.1', () => {
    const addr = probe.address();
    if (!addr || typeof addr === 'string') return reject(new Error('unexpected probe address'));
    const { port } = addr;
    probe.close((err) => (err ? reject(err) : resolve(port)));
  });
});

let flakyHits = 0;
let lastFlakyAt = 0;
let flakyRecovered = false;
const server = Bun.serve({
  hostname: '127.0.0.1',
  port: 0,
  fetch(request) {
    const path = new URL(request.url).pathname;
    if (path === '/ok') {
      return new Response('<!doctype html><title>OK Page</title><h1>OK</h1>', {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' },
      });
    }
    if (path === '/flaky') {
      const now = Date.now();
      if (lastFlakyAt > 0 && now - lastFlakyAt > 150) flakyRecovered = true;
      lastFlakyAt = now;
      flakyHits += 1;
      if (!flakyRecovered) {
        // Trigger a deterministic NSURLErrorHTTPTooManyRedirects provisional failure on the first load.
        return new Response(null, {
          status: 302,
          headers: { Location: '/flaky', 'Cache-Control': 'no-store' },
        });
      }
      return new Response('<!doctype html><title>Recovered Page</title><h1>Recovered</h1>', {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' },
      });
    }
    return new Response(null, { status: 404 });
  },
});

const directory = mkdtempSync(join(tmpdir(), 'load-error-'));
try {
  const file = join(directory, 'load-error.test.contract');
  const template = readFileSync(new URL('./load-error.contract-test', import.meta.url), 'utf8');
  writeFileSync(
    file,
    template
      .replaceAll('OK_URL', `${server.url.origin}/ok`)
      .replaceAll('FAIL_URL', `http://127.0.0.1:${deadPort}/unreachable`)
      .replaceAll('FLAKY_URL', `${server.url.origin}/flaky`),
  );
  const run = Bun.spawn(['bun', 'exact.mjs', 'test', 'ios', file, ...process.argv.slice(2)], {
    stdout: 'inherit',
    stderr: 'inherit',
  });
  assert.equal(await run.exited, 0, `iOS load-error test failed (flakyHits=${flakyHits})`);
  assert.ok(flakyHits >= 2, `expected /flaky to be hit at least twice, saw ${flakyHits}`);
} finally {
  server.stop(true);
  rmSync(directory, { recursive: true, force: true });
}
