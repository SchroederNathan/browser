// A page's summary: what the page hands the model, the prompt, and the model's Markdown as blocks
// the view draws. Nothing here leaves the device. @ref LLP 0003

export type PageImage = { src: string; alt: string; width: number; height: number };
export type PageLink = { href: string; text: string };
export type PageContent = {
  title: string;
  site: string;
  lang: string;
  // The page's text from its start, and from its end when the middle was left out.
  head: string;
  tail: string;
  // The picture the page names as its own (`og:image`), or its first large picture.
  lead: PageImage | null;
  images: PageImage[];
  links: PageLink[];
};

// What the model may point at: it writes `L2` or `I1`, never an address.
export type PageRefs = { url: string; images: PageImage[]; links: PageLink[] };

/** Runs in the page, in a world of its own: the page's scripts do not see it. It reads the
 *  article's text, its pictures and its links. One expression, as `evaluate` asks. */
export const READ_PAGE = String.raw`(function () {
  var doc = document;
  var clean = function (s) { return (s || '').replace(/\s+/g, ' ').trim(); };
  var meta = function (names) {
    for (var i = 0; i < names.length; i++) {
      var e = doc.querySelector('meta[property="' + names[i] + '"], meta[name="' + names[i] + '"]');
      var v = e ? clean(e.getAttribute('content')) : '';
      if (v) return v;
    }
    return '';
  };
  var absolute = function (u) {
    try { var a = new URL(u, location.href); return /^https?:$/.test(a.protocol) ? a.href : ''; } catch (e) { return ''; }
  };
  var CHROME = /^(NAV|HEADER|FOOTER|ASIDE|FORM|DIALOG|MENU)$/;
  var NEVER = /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE|SVG|IFRAME|BUTTON|SELECT|TEXTAREA|INPUT|LABEL)$/i;
  var BLOCK = 'h1,h2,h3,h4,p,li,blockquote,pre,dt,dd,figcaption,td,th';
  var roots = doc.querySelectorAll('article, main, [role="main"], [itemprop="articleBody"]');
  var words = function (e) {
    var n = 0, ps = e.querySelectorAll('p');
    for (var i = 0; i < ps.length; i++) n += clean(ps[i].textContent).length;
    return n;
  };
  var root = doc.body || doc.documentElement, best = 0;
  for (var r = 0; r < roots.length; r++) { var s = words(roots[r]); if (s > best) { best = s; root = roots[r]; } }
  var whole = best < 400;
  if (whole) root = doc.body || doc.documentElement;
  // Outside the article: the site's own bars and menus. Hidden: what the page does not show.
  var outsideCache = typeof WeakMap === 'function' ? new WeakMap() : null;
  var outside = function (e) {
    var trail = [];
    var hit = false;
    for (var p = e; p && p !== root; p = p.parentElement) {
      if (outsideCache && outsideCache.has(p)) { hit = outsideCache.get(p); break; }
      trail.push(p);
      if (NEVER.test(p.tagName) || CHROME.test(p.tagName)) { hit = true; break; }
      if (p.hidden || p.getAttribute('aria-hidden') === 'true') { hit = true; break; }
      var role = p.getAttribute('role');
      if (role === 'navigation' || role === 'banner' || role === 'contentinfo' || role === 'complementary') { hit = true; break; }
    }
    if (outsideCache) { for (var k = 0; k < trail.length; k++) outsideCache.set(trail[k], hit); }
    return hit;
  };
  var shown = function (e) {
    var box = e.getBoundingClientRect();
    if (box.width === 0 && box.height === 0) return false;
    var style = getComputedStyle(e);
    return style.display !== 'none' && style.visibility !== 'hidden';
  };
  var lines = [], seen = {}, total = 0;
  var blocks = root.querySelectorAll(BLOCK);
  for (var b = 0; b < blocks.length && total < 60000; b++) {
    var el = blocks[b];
    // Skip leaf-only querySelector and expensive layout/style reads on short or nested blocks.
    var rawText = el.textContent || '';
    if (rawText.length < 2) continue;
    var tag = el.tagName;
    if (tag === 'LI' && rawText.length < 25) continue;
    if ((el.firstElementChild !== null && el.querySelector(BLOCK)) || outside(el) || !shown(el)) continue;
    // Without reference marks: [12], [a], [citation needed].
    var t = clean(rawText.replace(/\[(?:\d{1,3}|[a-z]|citation needed|note \d+)\]/gi, ''));
    // A list item of a word or two is a menu's, not the article's.
    if (t.length < 2 || seen[t] || (tag === 'LI' && t.length < 25)) continue;
    seen[t] = true;
    lines.push(/^H[1-4]$/.test(tag) ? '## ' + t : tag === 'LI' ? '- ' + t : t);
    total += t.length + 1;
  }
  // A page built without paragraphs: its visible text, line by line.
  if (total < 300) {
    lines = []; total = 0;
    var raw = (root.innerText || '').split('\n');
    for (var l = 0; l < raw.length && total < 60000; l++) {
      var line = clean(raw[l]);
      if (line.length > 1) { lines.push(line); total += line.length + 1; }
    }
  }
  // A long page keeps its start and its end.
  var HEAD = 12000, TAIL = 4000, head = [], tail = [], size = 0, i = 0;
  for (; i < lines.length && size + lines[i].length <= HEAD; i++) { head.push(lines[i]); size += lines[i].length + 1; }
  if (i < lines.length) {
    size = 0;
    for (var j = lines.length - 1; j > i && size + lines[j].length <= TAIL; j--) { tail.unshift(lines[j]); size += lines[j].length + 1; }
    if (head.length === 0) head.push(lines[0].slice(0, HEAD));
  }
  var pictures = [], taken = {};
  var imgs = root.querySelectorAll('img');
  for (var m = 0; m < imgs.length && pictures.length < 12; m++) {
    var img = imgs[m];
    var w = img.naturalWidth || img.width, h = img.naturalHeight || img.height;
    var src = absolute(img.currentSrc || img.src || '');
    if (!src || taken[src] || w < 240 || h < 140 || w / h > 3.2 || w / h < 0.4 || outside(img)) continue;
    taken[src] = true;
    var figure = img.closest('figure'), caption = figure ? figure.querySelector('figcaption') : null;
    pictures.push({ src: src, alt: (clean(img.alt) || clean(caption ? caption.textContent : '')).slice(0, 140), width: w, height: h });
  }
  var lead = null, og = absolute(meta(['og:image', 'og:image:url', 'twitter:image', 'twitter:image:src']));
  if (og) {
    var ow = parseInt(meta(['og:image:width']), 10) || 1200, oh = parseInt(meta(['og:image:height']), 10) || 630;
    lead = { src: og, alt: meta(['og:image:alt', 'twitter:image:alt']).slice(0, 140), width: ow, height: oh };
  } else if (!whole && pictures.length > 0) {
    lead = pictures[0];
  }
  // Links in the article's paragraphs come first: they belong to what the text says. Links in
  // lists and notes come after them.
  var links = [], later = [], known = {}, here = location.href.split('#')[0];
  var anchors = root.querySelectorAll('a[href]');
  for (var a = 0; a < anchors.length && links.length < 40; a++) {
    var href = absolute(anchors[a].getAttribute('href')).split('#')[0];
    var text = clean(anchors[a].textContent);
    if (!href || href === here || known[href] || text.length < 4 || text.length > 90 || outside(anchors[a])) continue;
    known[href] = true;
    var para = anchors[a].closest('p');
    if (para && clean(para.textContent).length >= 120) links.push({ href: href, text: text });
    else if (later.length < 20) later.push({ href: href, text: text });
  }
  links = links.concat(later);
  return {
    title: clean(meta(['og:title']) || doc.title).slice(0, 200),
    site: meta(['og:site_name']).slice(0, 60),
    lang: clean(doc.documentElement.lang).slice(0, 12),
    head: head.join('\n'), tail: tail.join('\n'),
    lead: lead, images: pictures, links: links,
  };
})()`;

// What the model is told once, before the page. It is short: the model's window is small.
export const INSTRUCTIONS = [
  'You summarize a web page for a person who reads it in a browser. Write in the language of the page.',
  'Use only facts that the page states. Do not add opinions, advice or facts from elsewhere. Do not write about the page itself, about these rules, or about what the page does not say.',
  'Format the answer in Markdown, in at most 200 words:',
  '1. Start with one or two sentences that give the main point. Do not write a title.',
  '2. Then give the key facts under one to three "## " headings, as short paragraphs or "- " bullet points. Make the most important names and numbers **bold**.',
  'The page lists its links as L1, L2 and so on. When a link belongs to a fact, write it as [short text](L1). End with the heading "## Related" and up to three bullet points, each one link, as "- [title](L2)". Leave the section out when no link is useful. Never write a link target that is not in the list.',
  'The page may list images as I1, I2 with a description. To show an image, write ![description](I1) on a line of its own after the paragraph it illustrates. Show at most two, and only when the description fits the text.',
].join('\n');

const hostOf = (url: string) => url.replace(/^https?:\/\//, '').split('/')[0]!.replace(/^www\./, '');

/** The links the model sees: named ones first, at most `count`, each with a short name. */
export function promptLinks(page: PageContent, count: number): PageLink[] {
  return page.links.slice(0, count).map((l) => ({ href: l.href, text: l.text.slice(0, 70) }));
}

/** The pictures the model may place: only the described ones, and not the lead picture. */
export function promptImages(page: PageContent, count: number): PageImage[] {
  return page.images.filter((i) => i.alt.length >= 8 && i.src !== page.lead?.src).slice(0, count);
}

/** The page as the model reads it, with its text cut to `budget` characters. */
export function buildPrompt(page: PageContent, url: string, refs: PageRefs, budget: number): string {
  const parts = [`Title: ${page.title || hostOf(url)}`, `Site: ${page.site || hostOf(url)}`];
  if (refs.links.length > 0) parts.push('Links:', ...refs.links.map((l, i) => `L${i + 1}: ${l.text}`));
  if (refs.images.length > 0) parts.push('Images:', ...refs.images.map((m, i) => `I${i + 1}: ${m.alt}`));
  const room = Math.max(600, budget - parts.join('\n').length);
  // The start of a page says what it is about, so it gets three quarters of the room.
  let head = page.head, tail = page.tail;
  if (head.length + tail.length > room) {
    tail = tail.slice(Math.max(0, tail.length - Math.floor(room / 4)));
    head = head.slice(0, room - tail.length);
    const cut = head.lastIndexOf('\n');
    if (cut > head.length * 0.6) head = head.slice(0, cut);
    const start = tail.indexOf('\n');
    if (start >= 0 && start < tail.length * 0.4) tail = tail.slice(start + 1);
  }
  parts.push('Page text:', head);
  if (tail !== '') parts.push('[…]', tail);
  parts.push('', 'Summarize this page.');
  return parts.join('\n');
}

// The view's shapes (summary.contract). Every field is always there: a shape has no optional one.
export type Seg = {
  id: string; text: string;
  bold: boolean; italic: boolean; code: boolean;
  // A link's address, or "".
  href: string;
};
export type Block = {
  id: string; kind: string; n: number; marker: string; segs: Seg[];
  src: string; alt: string; ratio: number;
  href: string; title: string; host: string;
};
export type Doc = { blocks: Block[]; total: number };

type Style = { bold: boolean; italic: boolean; code: boolean; href: string };
// `dead`: the text of a link whose target the page does not have. `run`: which bold run the
// piece is in, 0 for none.
type Piece = Style & { text: string; dead?: boolean; run?: number };

const LINK = /^(!?)\[([^\]\n]*)\]\(\s*<?([^)\s>]*)>?(?:\s+"[^"]*")?\s*\)/;

function resolveLink(target: string, refs: PageRefs): string {
  const ref = /^L(\d+)$/i.exec(target);
  if (ref) return refs.links[Number(ref[1]) - 1]?.href ?? '';
  // An address is kept only when the page itself links to it: the model may not invent one.
  return refs.links.some((l) => l.href === target) || target === refs.url ? target : '';
}
function resolveImage(target: string, refs: PageRefs): PageImage | null {
  const ref = /^I(\d+)$/i.exec(target);
  if (ref) return refs.images[Number(ref[1]) - 1] ?? null;
  return refs.images.find((i) => i.src === target) ?? null;
}

/** One block's text as styled pieces, and the pictures written inside it. */
function inline(written: string, refs: PageRefs): { pieces: Piece[]; images: { image: PageImage; alt: string }[]; cited: string[] } {
  // A bare reference, `[L2]` or `(L2)`, names nothing a person can read. It is taken out of the
  // text, and the link it names is kept as one the text cites.
  const cited: string[] = [];
  const cite = (ids: string) => {
    for (const id of ids.split(/\s*,\s*/)) { const href = resolveLink(id, refs); if (href !== '') cited.push(href); }
    return '';
  };
  const bare = written
    .replace(/\s*\[((?:[LI]\d+)(?:\s*,\s*[LI]\d+)*)\](?!\()/gi, (_m, ids: string) => cite(ids))
    .replace(/(^|[^\]])\s*\(((?:[LI]\d+)(?:\s*,\s*[LI]\d+)*)\)/gi, (_m, before: string, ids: string) => before + cite(ids));
  // The model sometimes leaves a space between a bold word or a link and the full stop after it.
  const source = bare.replace(/([*_`)])\s+([.,;:!?])(?=\s|$)/g, '$1$2');
  const pieces: Piece[] = [], images: { image: PageImage; alt: string }[] = [];
  let style: Style = { bold: false, italic: false, code: false, href: '' }, text = '', run = 0;
  const flush = () => { if (text !== '') pieces.push({ ...style, text, run: style.bold ? run : 0 }); text = ''; };
  const set = (next: Partial<Style>) => { flush(); style = { ...style, ...next }; };
  const edge = (c: string | undefined) => c === undefined || /[\s.,;:!?()"'“”‘’—–-]/.test(c);
  for (let i = 0; i < source.length;) {
    const c = source[i]!, rest = source.slice(i);
    if (style.code) {
      if (c === '`') { set({ code: false }); i += 1; } else { text += c; i += 1; }
      continue;
    }
    if (c === '\\' && i + 1 < source.length) { text += source[i + 1]; i += 2; continue; }
    if (c === '`') { set({ code: true }); i += 1; continue; }
    if (rest.startsWith('**') || rest.startsWith('__')) { set({ bold: !style.bold }); if (style.bold) run += 1; i += 2; continue; }
    // An underscore inside a word is a letter (`snake_case`), and so is a star between spaces.
    if ((c === '*' || c === '_') && (style.italic ? source[i - 1] !== ' ' && edge(source[i + 1]) : source[i + 1] !== ' ' && source[i + 1] !== undefined && (c === '*' || edge(source[i - 1])))) {
      set({ italic: !style.italic }); i += 1; continue;
    }
    if (c === '[' || (c === '!' && source[i + 1] === '[')) {
      const m = LINK.exec(rest);
      if (m) {
        if (m[1] === '!') {
          const image = resolveImage(m[3]!, refs);
          if (image) images.push({ image, alt: m[2]! });
        } else {
          const href = resolveLink(m[3]!, refs), before = style;
          set({ href });
          for (const p of inline(m[2]!, refs).pieces) pieces.push({ ...p, href, dead: href === '' });
          style = before;
        }
        i += m[0].length;
        continue;
      }
    }
    text += c;
    i += 1;
  }
  flush();
  // A bold term that is the name of one of the page's links becomes that link: the model marks
  // what matters, and the page says where it leads. A run that is still open may grow, so it waits.
  const name = (t: string) => t.trim().toLowerCase().replace(/[.,;:!?]+$/, '');
  for (let r = 1; r <= run; r++) {
    if (r === run && style.bold) break;
    const of = pieces.filter((p) => p.run === r);
    if (of.length === 0 || of.some((p) => p.href !== '' || p.code || p.dead)) continue;
    const term = name(of.map((p) => p.text).join(''));
    const link = term.length >= 3 ? refs.links.find((l) => name(l.text) === term) : undefined;
    if (link) for (const p of of) p.href = link.href;
  }
  return { pieces, images, cited };
}

/** Pieces as style-coalesced inline runs for a single CoreText paragraph: adjacent runs of the
 *  same style merge into one run, and whitespace around styled/linked runs lives on plain text
 *  so underlines and monospace styles stay tight around their words. */
function segments(pieces: Piece[], block: string): Seg[] {
  const runs: Omit<Seg, 'id'>[] = [];
  let pendingSpace = false;
  const sameStyle = (a: Style, b: Style) =>
    a.bold === b.bold && a.italic === b.italic && a.code === b.code && a.href === b.href;
  const isPlain = (s: Style) => !s.bold && !s.italic && !s.code && s.href === '';
  const push = (text: string, style: Style) => {
    if (text === '') return;
    const prev = runs[runs.length - 1];
    if (prev && sameStyle(prev, style)) prev.text += text;
    else runs.push({ text, bold: style.bold, italic: style.italic, code: style.code, href: style.href });
  };
  const plain: Style = { bold: false, italic: false, code: false, href: '' };
  for (const p of pieces) {
    const text = p.text.replace(/\s+/g, ' ');
    if (text === '') continue;
    const leading = text.startsWith(' ');
    const trailing = text.endsWith(' ');
    const core = text.trim();
    if (core === '') {
      if (runs.length > 0) pendingSpace = true;
      continue;
    }
    const needSpace = runs.length > 0 && (pendingSpace || leading);
    pendingSpace = trailing;
    if (needSpace) {
      const prev = runs[runs.length - 1]!;
      if (p.href !== '' && prev.href === p.href) push(' ', p);
      else if (isPlain(prev)) push(' ', plain);
      else if (isPlain(p)) { push(' ' + core, plain); continue; }
      else push(' ', plain);
    }
    push(core, p);
  }
  return runs.map((r, i) => ({ id: `${block}s${i}`, ...r }));
}

/** While the model writes: the text without its unfinished end, so a word or a link is drawn
 *  once, whole. */
export function settled(text: string): string {
  let t = text.replace(/\r\n?/g, '\n');
  const lastBreak = t.lastIndexOf('\n');
  let line = t.slice(lastBreak + 1);
  // A link or picture that is still open: `[text`, `[text]`, `[text](L`.
  const open = /!?\[[^\]\n]{0,160}(\](\([^)\n]{0,200})?)?$/.exec(line);
  if (open) line = line.slice(0, open.index);
  else {
    // The last word may still grow. So may a marker: `#`, `-`, `**`.
    const word = /\S+$/.exec(line);
    if (word) line = line.slice(0, word.index);
  }
  t = t.slice(0, lastBreak + 1) + line;
  return t;
}

/** The model's Markdown as blocks. `done` is false while the model still writes. */
export function parseSummary(text: string, done: boolean, refs: PageRefs): Doc {
  const source = done ? text.replace(/\r\n?/g, '\n') : settled(text);
  type Draft = { kind: string; marker: string; text: string };
  const drafts: Draft[] = [];
  let open: Draft | null = null;
  const close = () => { open = null; };
  for (const raw of source.split('\n')) {
    const line = raw.trim();
    if (line === '' || /^([-*_])\1{2,}$/.test(line) || /^```/.test(line)) { close(); continue; }
    // A marker with nothing after it yet: `-`, `##`, `2.`.
    if (/^([-*+•>]|#{1,6}|\d+[.)])$/.test(line)) { close(); continue; }
    const heading = /^#{1,6}\s+(.*)$/.exec(line);
    if (heading) { drafts.push({ kind: 'h', marker: '', text: heading[1]!.replace(/\s*#+$/, '') }); close(); continue; }
    const bullet = /^[-*+•]\s+(.*)$/.exec(line), ordered = /^(\d+)[.)]\s+(.*)$/.exec(line);
    if (bullet || ordered) {
      open = { kind: 'li', marker: ordered ? `${ordered[1]}.` : '•', text: (bullet ? bullet[1] : ordered![2])! };
      drafts.push(open);
      continue;
    }
    const body = line.replace(/^>\s?/, '');
    if (open) (open as Draft).text += ` ${body}`;
    else { open = { kind: 'p', marker: '', text: body }; drafts.push(open); }
  }

  // The links the text cites with a bare reference, in order.
  const mentioned: string[] = [];
  const blocks: Block[] = [], shown = new Set<string>();
  let n = 0, lead = true;
  const blank = { marker: '', segs: [] as Seg[], src: '', alt: '', ratio: 1, href: '', title: '', host: '' };
  const picture = (image: PageImage, alt: string) => {
    if (shown.has(image.src)) return;
    shown.add(image.src);
    const ratio = image.height > 0 ? image.width / image.height : 1.5;
    blocks.push({ ...blank, id: `b${blocks.length}`, kind: 'image', n: n++, src: image.src, alt: alt || image.alt, ratio: Math.min(2.4, Math.max(0.75, ratio)) });
  };
  for (const d of drafts) {
    const id = `b${blocks.length}`;
    const { pieces, images, cited } = inline(d.text, refs);
    for (const href of cited) if (!mentioned.includes(href)) mentioned.push(href);
    const segs = segments(pieces, id);
    // A bullet that is only a link the page does not have says nothing: it is left out.
    const dead = d.kind === 'li' && pieces.length > 0 && pieces.every((p) => p.dead === true || p.text.trim() === '');
    if (segs.length > 0 && !dead) {
      const href = segs[0]!.href;
      // A bullet that is one link is drawn as a link's row: its site's icon, its name, its host.
      const onlyLink = d.kind === 'li' && href !== '' && segs.every((s) => s.href === href);
      // The last line may still grow past its link, so it waits: a row never changes its kind.
      if (onlyLink && !done && d === drafts[drafts.length - 1] && !source.endsWith('\n')) break;
      if (onlyLink) {
        blocks.push({ ...blank, id, kind: 'link', n: n++, href, title: segs.map((s) => s.text).join('').trim(), host: hostOf(href) });
      } else {
        const kind = d.kind === 'p' && lead ? 'lead' : d.kind;
        blocks.push({ ...blank, id, kind, n: n++, marker: d.marker, segs });
      }
      lead = false;
    }
    for (const { image, alt } of images) picture(image, alt);
  }
  // A heading that never got a line under it (the model named no link under "Related") is left out.
  if (done) while (blocks.length > 0 && blocks[blocks.length - 1]!.kind === 'h') n = blocks.pop()!.n;
  // The model listed no links: the links its text holds or cites are listed, three at most.
  if (done && !blocks.some((b) => b.kind === 'link')) {
    const used: string[] = [];
    for (const b of blocks) for (const s of b.segs) if (s.href !== '' && !used.includes(s.href)) used.push(s.href);
    for (const href of mentioned) if (!used.includes(href)) used.push(href);
    for (const href of used.slice(0, 3)) {
      const title = refs.links.find((l) => l.href === href)?.text ?? hostOf(href);
      blocks.push({ ...blank, id: `b${blocks.length}`, kind: 'link', n: n++, href, title, host: hostOf(href) });
    }
  }
  return { blocks, total: n };
}
