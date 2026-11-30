// The summary's Markdown parser and prompt: `bun test tests/summary.test.ts`.
import { expect, test } from 'bun:test';
import { buildPrompt, parseSummary, settled, type PageContent, type PageRefs } from '../summary.ts';

const refs: PageRefs = {
  url: 'https://example.com/post',
  links: [{ href: 'https://example.com/a', text: 'Alpha guide' }, { href: 'https://docs.example.org/b', text: 'Beta docs' }],
  images: [{ src: 'https://example.com/one.jpg', alt: 'A chart of sales', width: 1200, height: 800 }],
};
const words = (doc: ReturnType<typeof parseSummary>, i: number) => doc.blocks[i]!.segs.map((s) => s.text + (s.gap ? ' ' : '')).join('');

test('blocks: a lead, a heading, bullets, a picture and link rows', () => {
  const doc = parseSummary([
    'Sales **rose 12%** this year, the [report](L1) says.',
    '',
    '## Key facts',
    '- Revenue was *record* high.',
    '1. Costs fell.',
    '',
    '![Sales chart](I1)',
    '',
    '## Related',
    '- [Alpha guide](L1)',
    '- [Made up](https://evil.example/x)',
  ].join('\n'), true, refs);
  expect(doc.blocks.map((b) => b.kind)).toEqual(['lead', 'h', 'li', 'li', 'image', 'h', 'link']);
  expect(words(doc, 0)).toBe('Sales rose 12% this year, the report says.');
  const lead = doc.blocks[0]!.segs;
  expect(lead.filter((s) => s.bold).map((s) => s.text)).toEqual(['rose', '12%']);
  expect(lead.find((s) => s.text === 'report')!.href).toBe('https://example.com/a');
  expect(lead.find((s) => s.text === 'report')!.gap).toBe(true);
  expect(lead.at(-1)!.text).toBe('says.');
  expect(doc.blocks[3]!.marker).toBe('1.');
  expect(doc.blocks[4]!.src).toBe('https://example.com/one.jpg');
  expect(doc.blocks[4]!.ratio).toBe(1.5);
  expect(doc.blocks[6]).toMatchObject({ kind: 'link', href: 'https://example.com/a', title: 'Alpha guide', host: 'example.com' });
  // A bullet that is only a link the page does not have is left out. Inside a sentence, such a
  // link stays as text.
  const made = parseSummary('See [this](https://evil.example/x) now.', true, refs);
  expect(made.blocks[0]!.segs.map((s) => [s.text, s.href])).toEqual([['See', ''], ['this', ''], ['now.', '']]);
  // Every part and every row has its own place in the order.
  const order = doc.blocks.flatMap((b) => (b.segs.length > 0 ? b.segs.map((s) => s.n) : [b.n]));
  expect(order).toEqual(order.map((_, i) => i));
  expect(doc.total).toBe(order.length);
});

test('a link ends before the punctuation after it', () => {
  const doc = parseSummary('See [the guide](L1).', true, refs);
  expect(doc.blocks[0]!.segs.map((s) => [s.text, s.href !== '', s.gap, s.join])).toEqual([
    ['See', false, true, false], ['the', true, true, true], ['guide', true, false, false], ['.', false, false, false],
  ]);
});

test('a space the model leaves before a full stop is removed', () => {
  const doc = parseSummary('Wind from **coronal holes** . See [the guide](L1) , too.', true, refs);
  expect(words(doc, 0)).toBe('Wind from coronal holes. See the guide, too.');
});

test('a bare reference is taken out of the text, and its link is listed', () => {
  const doc = parseSummary('Sales **rose** [L2]. Costs fell (L1), too [L9].', true, refs);
  expect(words(doc, 0)).toBe('Sales rose. Costs fell, too.');
  expect(doc.blocks.slice(1).map((b) => [b.kind, b.href])).toEqual([['link', 'https://docs.example.org/b'], ['link', 'https://example.com/a']]);
});

test('while the model writes, an unfinished end is not drawn', () => {
  expect(settled('Sales rose 12% thi')).toBe('Sales rose 12% ');
  expect(settled('Read [the gui')).toBe('Read ');
  expect(settled('Read [the guide](L')).toBe('Read ');
  expect(settled('Read [the guide](L1) now')).toBe('Read [the guide](L1) ');
  expect(settled('Line one\n## Hea')).toBe('Line one\n## ');
  const early = parseSummary('Sales rose.\n\n## Key facts\n- [Alp', false, refs);
  expect(early.blocks.map((b) => b.kind)).toEqual(['lead', 'h']);
  const later = parseSummary('Sales rose.\n\n## Key facts\n- [Alpha](L1) is', false, refs);
  // Parts keep their ids as the text grows, so the view keeps their nodes.
  expect(later.blocks[0]!.segs.map((s) => s.id)).toEqual(early.blocks[0]!.segs.map((s) => s.id));
  // A bullet that is one link so far waits for its line to end: a row never changes its kind.
  expect(later.blocks.map((b) => b.kind)).toEqual(['lead', 'h']);
  expect(parseSummary('Sales rose.\n\n## Key facts\n- [Alpha](L1) is a guide', false, refs).blocks[2]!.kind).toBe('li');
  expect(parseSummary('Sales rose.\n\n## Key facts\n- [Alpha](L1)\n', false, refs).blocks[2]!.kind).toBe('link');
});

test('a heading with nothing under it is left out at the end', () => {
  expect(parseSummary('Point.\n\n## Related\n', true, refs).blocks.map((b) => b.kind)).toEqual(['lead']);
  expect(parseSummary('Point.\n\n## Related\n', false, refs).blocks.map((b) => b.kind)).toEqual(['lead', 'h']);
});

test('the prompt keeps the start and the end of a long page inside its budget', () => {
  const page: PageContent = {
    title: 'Post', site: 'Example', lang: 'en', lead: null, images: refs.images, links: refs.links,
    head: Array.from({ length: 300 }, (_, i) => `Start line ${i} of the article text.`).join('\n'),
    tail: Array.from({ length: 80 }, (_, i) => `End line ${i} of the article text.`).join('\n'),
  };
  const prompt = buildPrompt(page, refs.url, refs, 3000);
  expect(prompt.length).toBeLessThanOrEqual(3100);
  expect(prompt).toContain('L2: Beta docs');
  expect(prompt).toContain('I1: A chart of sales');
  expect(prompt).toContain('Start line 0 ');
  expect(prompt).toContain('End line 79 ');
  expect(prompt).toContain('[…]');
});

test('a bold term that names a link of the page becomes that link, and the links are listed', () => {
  const doc = parseSummary('The **Alpha guide** explains it. Read the **beta docs**, and the **Gamma** notes.', true, refs);
  const lead = doc.blocks[0]!.segs;
  expect(lead.filter((s) => s.href === 'https://example.com/a').map((s) => s.text)).toEqual(['Alpha', 'guide']);
  expect(lead.filter((s) => s.href === 'https://docs.example.org/b').map((s) => s.text)).toEqual(['beta', 'docs']);
  expect(lead.find((s) => s.text === 'Gamma')!.href).toBe('');
  expect(doc.blocks.slice(1).map((b) => [b.kind, b.title, b.host])).toEqual([['link', 'Alpha guide', 'example.com'], ['link', 'Beta docs', 'docs.example.org']]);
  // While the model writes, an open bold run is not a link yet, and no rows are added.
  const early = parseSummary('The **Alpha guide', false, refs);
  expect(early.blocks[0]!.segs.every((s) => s.href === '')).toBe(true);
  expect(early.blocks.length).toBe(1);
});
