// Every non-capsule, non-circle border-radius uses continuous corner curves
// (`corner-shape="-exact-continuous"`), while full capsules and circles stay `round`.
// @ref LLP 0001#design-system
import { expect, test } from 'bun:test';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(import.meta.dir, '..');

function contractFiles(): string[] {
  return readdirSync(root)
    .filter((name) => name.endsWith('.contract') && !name.endsWith('.test.contract'))
    .sort();
}

function parseStyleShapes(files: string[]): Map<string, string> {
  const shapes = new Map<string, string>();
  for (const file of files) {
    const lines = readFileSync(join(root, file), 'utf8').split('\n');
    let current: string | null = null;
    for (const line of lines) {
      const header = line.match(/^style\s+(\w+)\s*$/);
      if (header) {
        current = header[1]!;
        continue;
      }
      if (current && line.trim() !== '' && !line.startsWith('  ')) {
        current = null;
      }
      if (current) {
        const shape = line.match(/^\s+corner-shape="([^"]+)"/);
        if (shape) shapes.set(current, shape[1]!);
      }
    }
  }
  return shapes;
}

test('every rounded rectangle uses -exact-continuous and every capsule or circle stays round', () => {
  const files = contractFiles();
  const styleShapes = parseStyleShapes(files);
  const violations: string[] = [];

  for (const file of files) {
    const lines = readFileSync(join(root, file), 'utf8').split('\n');
    let currentStyle: string | null = null;

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i]!;
      const trimmed = line.trim();
      if (trimmed.startsWith('//')) continue;

      const styleHeader = line.match(/^style\s+(\w+)\s*$/);
      if (styleHeader) {
        currentStyle = styleHeader[1]!;
        continue;
      }
      if (currentStyle && trimmed !== '' && !line.startsWith('  ')) {
        currentStyle = null;
      }

      const radiusMatch = line.match(/\bborder-(?:(?:top|bottom)-(?:left|right)-)?radius=([^\s]+)/);
      if (!radiusMatch) continue;
      const radiusValue = radiusMatch[1]!;
      const loc = `${file}:${i + 1}`;
      const isCapsuleOrCircle = radiusValue === '"radius.full"' || line.includes('border-radius=(sideSize / 2)');
      const isMorphingSheet = radiusValue === 'midRadius';

      if (currentStyle) {
        const shape = styleShapes.get(currentStyle);
        if (isCapsuleOrCircle) {
          if (shape === '-exact-continuous') violations.push(`${loc} (style ${currentStyle}): capsule must stay round`);
        } else if (shape !== '-exact-continuous') {
          violations.push(`${loc} (style ${currentStyle}): expected corner-shape="-exact-continuous"`);
        }
        continue;
      }

      const inlineShape = line.match(/\bcorner-shape=([^\s]+|\([^)]+\))/)?.[1];
      const className = line.match(/\bclass=(\w+)/)?.[1];
      const classShape = className ? styleShapes.get(className) : undefined;

      if (isMorphingSheet) {
        if (!line.includes('corner-shape=(open ? "-exact-continuous" : "round")')) {
          violations.push(`${loc}: morphing sheet must use continuous corners when open and round when closed`);
        }
      } else if (isCapsuleOrCircle) {
        if (inlineShape?.includes('-exact-continuous') || classShape === '-exact-continuous') {
          violations.push(`${loc}: capsule or circle must stay round`);
        }
      } else if (inlineShape !== '"-exact-continuous"' && classShape !== '-exact-continuous') {
        violations.push(`${loc}: expected corner-shape="-exact-continuous" on border-radius=${radiusValue}`);
      }
    }
  }

  expect(violations).toEqual([]);
});
