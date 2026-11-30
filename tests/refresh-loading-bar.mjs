import assert from 'node:assert/strict';
import { readFileSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

let hits = 0;
const server = Bun.serve({
  hostname: '127.0.0.1',
  port: 0,
  async fetch(request) {
    const path = new URL(request.url).pathname;
    if (path !== '/page') return new Response(null, { status: 404 });
    hits += 1;
    const version = hits;
    if (version === 2) await Bun.sleep(1200);
    if (version === 3) await Bun.sleep(900);
    return new Response(
      `<!doctype html><html><head><title>v${version}</title><style>body{font-family:-apple-system,sans-serif;padding:80px 24px;background:#fff;color:#171717;}</style></head><body><h1>Reload ${version}</h1></body></html>`,
      { headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' } },
    );
  },
});

const directory = mkdtempSync(join(tmpdir(), 'refresh-loading-bar-'));
try {
  const file = join(directory, 'refresh-loading-bar.test.contract');
  const template = readFileSync(new URL('./refresh-loading-bar.contract-test', import.meta.url), 'utf8');
  writeFileSync(file, template.replaceAll('FIXTURE_ORIGIN', server.url.origin));
  const run = Bun.spawn(['bun', 'exact.mjs', 'test', 'ios', file, ...process.argv.slice(2)], {
    stdout: 'inherit',
    stderr: 'inherit',
  });
  assert.equal(await run.exited, 0, `iOS refresh loading bar test failed (hits=${hits})`);
  assert.equal(hits, 4, `expected 4 page loads (initial + 3 reloads), saw ${hits}`);
} finally {
  server.stop(true);
  rmSync(directory, { recursive: true, force: true });
}
