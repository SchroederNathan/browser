// The data module: a page's summary, written by the device's own language model.
// The page's text goes to the model on this device and nowhere else. @ref LLP 0003
import type { Answer, Result, Sources } from './app.contract.d.ts';
import { addPreloadScript, evaluate } from '@exact/browser-automation';
import {
  abortLanguageModelResponse, createLanguageModel, destroyLanguageModel, measureContextUsage, promptStreaming,
} from '@exact/language-model';
import { INSTRUCTIONS, READ_PAGE, buildPrompt, parseSummary, promptImages, promptLinks, type PageContent, type PageRefs } from './summary.ts';

// `browser.automation` lets this code read a tab's page: `evaluate` runs `READ_PAGE` in it.
export const grants = 'browser.automation';

const code = (e: unknown) => (e as { code?: string }).code ?? '';
const message = (e: unknown) => (e as { message?: string }).message ?? String(e);

// The model's session for the newest summary. A response is read from its session, so the
// session stays until the next summary starts.
let session = '';
// What each response may point at: the page's links and pictures, by the response's id.
const pages = new Map<string, PageRefs>();
const NO_REFS: PageRefs = { url: '', images: [], links: [] };

// Tokens the window keeps for the instructions and for the answer. A token is about three
// characters of English; `measureContextUsage` counts exactly where the platform can.
const ANSWER_TOKENS = 700, INSTRUCTION_TOKENS = 340, CHARS_PER_TOKEN = 3;

async function release() {
  const old = session;
  session = '';
  if (old) try { await destroyLanguageModel({ session: old }); } catch { /* gone already */ }
}

type Read = Result<'readSummaryPage'>;
type Start = Result<'startSummary'>;
const unread = (error: string, detail = ''): Read => ({ ok: false, error, detail, lead: '', leadAlt: '', leadRatio: 1, links: 0, images: 0 });
const refused = (error: string, detail = ''): Start => ({ ok: false, error, detail, job: '' });

// The page that was read last, and the frame it is in. `startSummary` asks the model about it.
let read: { frame: string; page: PageContent } | null = null;
// Single-entry memo for `summaryDoc` so repeated reads with identical streaming state skip reparsing.
let lastDocKey = '';
let lastDocValue: Result<'summaryDoc'> | null = null;

// A token is about three characters of English and about one character of a script such as
// Chinese. This is an estimate from above for both.
const tokensOf = (text: string) => {
  let wide = 0;
  for (let i = 0; i < text.length; i++) if (text.charCodeAt(i) > 0x2e7f) wide++;
  return Math.ceil((text.length - wide) / CHARS_PER_TOKEN + wide * 1.2);
};

const sources: Sources = {
  // Read the page of the frame `frame`: its text, its links and its pictures. The sheet shows the
  // page's own picture from this answer, before the model is asked.
  readSummaryPage: async ([frame]): Promise<Read> => {
    read = null;
    let page: PageContent;
    try {
      const { result } = await evaluate({ id: frame, sandbox: 'summary', expression: READ_PAGE, awaitPromise: false });
      page = result as unknown as PageContent;
    } catch (e) {
      if (code(e) === 'InvalidStateError') {
        // Android WebView registers named execution worlds from the next document start; register
        // 'summary' for future navigations and read the initial document directly.
        try {
          await addPreloadScript({ id: frame, sandbox: 'summary', functionDeclaration: '() => {}' });
        } catch { /* ignore if unsupported */ }
        try {
          const { result } = await evaluate({ id: frame, expression: READ_PAGE, awaitPromise: false });
          page = result as unknown as PageContent;
        } catch (fallbackErr) {
          return unread('unreadable', code(fallbackErr) || message(fallbackErr));
        }
      } else {
        return unread('unreadable', code(e) || message(e));
      }
    }
    if (!page || typeof page.head !== 'string' || page.head.length + page.tail.length < 200) return unread('empty');
    read = { frame, page };
    const lead = page.lead;
    const links = promptLinks(page, 14).length;
    const images = (lead ? 1 : 0) + promptImages(page, 5).length;
    return {
      ok: true, error: '', detail: '',
      lead: lead?.src ?? '', leadAlt: lead?.alt ?? '',
      leadRatio: lead && lead.height > 0 ? lead.width / lead.height : 1.9,
      links, images,
    };
  },
  // Ask the model for a summary of the page that was read. `window` is the model's window in
  // tokens, from `languageModelAvailability`: the view reads it, so it is not asked again here
  // (the call takes about 0.4 s on the main thread, LLP 0003#timing). `attempt` counts the tries
  // after the model answered that the page was too long: each try sends less text.
  startSummary: async ([frame, url, attempt, window]): Promise<Start> => {
    if (!read || read.frame !== frame) return refused('unreadable', 'not read');
    const page = read.page;
    try {
      await release();
      const made = await createLanguageModel({ initialPrompts: [{ role: 'system', content: INSTRUCTIONS }] });
      session = made.id;
      const refs: PageRefs = { url, links: promptLinks(page, 14), images: promptImages(page, 5) };
      const room = Math.max(600, (window > 0 ? window : made.contextWindow) - ANSWER_TOKENS - INSTRUCTION_TOKENS);
      let budget = Math.floor(room * CHARS_PER_TOKEN * 0.6 ** attempt);
      let input = buildPrompt(page, url, refs, budget);
      // The model counts the prompt only when the estimate is near the window: the count takes
      // about 0.15 s.
      if (tokensOf(input) > room * 0.9) {
        try {
          const { usage } = await measureContextUsage({ session, input });
          if (usage > room) {
            budget = Math.floor((budget * room * 0.92) / usage);
            input = buildPrompt(page, url, refs, budget);
          }
        } catch { /* a platform that cannot count: the estimate stands */ }
      }
      const response = await promptStreaming({ session, input });
      pages.set(response.id, refs);
      for (const old of [...pages.keys()].slice(0, -3)) pages.delete(old);
      return { ok: true, error: '', detail: '', job: response.id };
    } catch (e) {
      const why = code(e);
      return refused(why === 'NotSupportedError' || why === 'NotAllowedError' ? 'unavailable' : 'failed', why || message(e));
    }
  },
  // The model's Markdown so far, as the blocks the sheet draws.
  summaryDoc: ([job, text, done]) => {
    const key = `${job}\0${done ? 1 : 0}\0${text}`;
    if (lastDocValue !== null && key === lastDocKey) return lastDocValue;
    lastDocKey = key;
    lastDocValue = { job, ...parseSummary(text, done, pages.get(job) ?? NO_REFS) };
    return lastDocValue;
  },
  stopSummary: async ([job]) => {
    if (job) try { await abortLanguageModelResponse({ response: job }); } catch { /* it has ended */ }
    return { ok: true };
  },
  captureAndroidTab: async ([frameId, path], _store, _storage, native) => {
    if (!native) return { ok: false, path: '' };
    try {
      const res = await native.later({ op: 'captureTab', frameId, path }) as { ok?: boolean; path?: string };
      return { ok: Boolean(res?.ok), path: res?.path ?? '' };
    } catch {
      return { ok: false, path: '' };
    }
  },
  androidFind: async ([frameId, query], _store, _storage, native) => {
    if (!native) return { active: 0, total: 0, query };
    try {
      const res = await native.later({ op: 'find', frameId, query }) as { active?: number; total?: number; query?: string };
      return { active: Number(res?.active ?? 0), total: Number(res?.total ?? 0), query: String(res?.query ?? '') };
    } catch {
      return { active: 0, total: 0, query };
    }
  },
  androidFindStep: async ([frameId, forward], _store, _storage, native) => {
    if (!native) return { active: 0, total: 0, query: '' };
    try {
      const res = await native.later({ op: 'findNext', frameId, forward }) as { active?: number; total?: number; query?: string };
      return { active: Number(res?.active ?? 0), total: Number(res?.total ?? 0), query: String(res?.query ?? '') };
    } catch {
      return { active: 0, total: 0, query: '' };
    }
  },
  androidFindClear: async ([frameId], _store, _storage, native) => {
    if (!native) return { ok: true };
    try {
      await native.later({ op: 'findClear', frameId });
    } catch { /* ignore */ }
    return { ok: true };
  },
  androidReload: async ([frameId], _store, _storage, native) => {
    if (!native) return { ok: false };
    try {
      const res = await native.later({ op: 'reload', frameId }) as { ok?: boolean };
      return { ok: Boolean(res?.ok) };
    } catch {
      return { ok: false };
    }
  },
  androidHistory: async ([frameId, delta], _store, _storage, native) => {
    if (!native) return { ok: false };
    try {
      const res = await native.later({ op: 'history', frameId, delta }) as { ok?: boolean };
      return { ok: Boolean(res?.ok) };
    } catch {
      return { ok: false };
    }
  },
  androidSyncInsets: async ([frameId], _store, _storage, native) => {
    if (!native) return { ok: true };
    try {
      await native.later({ op: 'syncInsets', frameId });
    } catch { /* ignore */ }
    return { ok: true };
  },
  androidPageLoaded: async ([frameId], _store, _storage, native) => {
    if (!native) return { ok: false, url: '', title: '', canGoBack: false, canGoForward: false };
    try {
      const res = await native.later({ op: 'pageLoaded', frameId }) as {
        ok?: boolean; url?: string; title?: string; canGoBack?: boolean; canGoForward?: boolean;
      };
      return {
        ok: Boolean(res?.ok),
        url: String(res?.url ?? ''),
        title: String(res?.title ?? ''),
        canGoBack: Boolean(res?.canGoBack),
        canGoForward: Boolean(res?.canGoForward),
      };
    } catch {
      return { ok: false, url: '', title: '', canGoBack: false, canGoForward: false };
    }
  },
};

export const answer: Answer = (source, args, store, storage, native) => sources[source](args, store, storage, native);
