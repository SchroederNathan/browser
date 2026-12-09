// Bottom-bar and sheet icon swaps use the shared `SwapSlot` component modeled on
// `transitions.dev` `icon-swap`: symmetric 250ms ease-in-out with 0.25x scale, 2px blur on
// GPU-composited hosts (Web/Android), CA-lowered opacity + scale on iOS, and instant swaps under
// Reduce Motion. @ref LLP 0001#tabs-button
import { expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(import.meta.dir, '..');

test('SwapSlot implements transitions.dev icon-swap motion and reduced-motion guard', () => {
  const design = readFileSync(join(root, 'design.contract'), 'utf8');
  const block = design.slice(design.indexOf('component SwapSlot'));
  const end = block.indexOf('\n\n//');
  const swapSlot = end === -1 ? block : block.slice(0, end);

  expect(swapSlot).toContain('scale=(shown or still ? 1 : 0.25)');
  expect(swapSlot).toContain('opacity=(shown ? 1 : 0)');
  expect(swapSlot).toContain('filter=(shown or still ? "none" : "blur(2px)")');
  expect(swapSlot).toContain('transition=(still ? "none" : "opacity 250ms ease-in-out, scale 250ms ease-in-out")');
  expect(swapSlot).toContain(
    'transition=(still ? "none" : "opacity 250ms ease-in-out, filter 250ms ease-in-out, scale 250ms ease-in-out")',
  );
});

test('bottom-bar left, right, and middle icon swaps use SwapSlot with reduced motion', () => {
  const app = readFileSync(join(root, 'app.contract'), 'utf8');
  const barSection = app.slice(app.indexOf('testId="bar-middle-surface"'));

  const swaps = barSection
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line.startsWith('SwapSlot('));
  expect(swaps.length).toBe(5);
  for (const call of swaps) {
    expect(call).toContain('still=viewport.prefersReducedMotion');
    expect(call).toContain('ios=ios');
  }
});
