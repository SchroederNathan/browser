# LLP 0003: Page summaries on the device

**Type:** RFC
**Status:** Draft
**Systems:** App
**Author:** Claude (not yet reviewed by a maintainer)
**Date:** 2026-11-29
**Related:** LLP 0000, LLP 0001

Provenance: `[observed]` names where a fact was seen. `[confirmed]` names the person who stated it and
the date. A line marked *Agent decision* is a choice the agent made while it built the feature. No
maintainer has ratified an agent decision.

## Summary

Summarize in the page menu writes a summary of the current page. The device's own language model
writes it, so the page's text does not leave the device: Apple Intelligence on iOS and Gemini Nano
on Android (`@exact/language-model`). The summary is Markdown. It comes into the sheet word by word
while the model writes, with pictures and links of the page.

## Requirements

These come from the request. `[confirmed]` Nathan Schroeder, 2026-11-29.

1. The model runs fully on the device. The first one is Apple Intelligence, on devices that support
   it.
2. A Summarize button writes a summary of the page.
3. The model answers in Markdown, and the app formats it.
4. The summary streams in.
5. The summary finds pictures, and links that fit the information.
6. The colours are neutral.
7. The text comes in with a smooth animation as it arrives.
8. A picture has a good skeleton while it loads.
9. A shader draws a progressive glass blur, and the content comes up out of the bottom of the
   screen. The request first named Metal, then WebGPU, then wgpu: the shader is to run the way
   Exact's shaders do.

## Pipeline

| Step | Where | What it does |
| --- | --- | --- |
| Read the page | `readSummaryPage` in `app.ts`, `READ_PAGE` in `summary.ts` | `evaluate` from `@exact/browser-automation` runs one script in the tab's frame. The script returns the article's text, its pictures and its links. |
| Ask the model | `startSummary` in `app.ts` | `createLanguageModel` and `promptStreaming` from `@exact/language-model`. |
| Read the answer | `reply` in `app.contract` | `languageModelResponse` is read again while the model writes. |
| Make blocks | `summaryDoc` in `app.ts`, `parseSummary` in `summary.ts` | The Markdown so far becomes blocks of style-coalesced inline runs. |
| Draw | `SummarySheet` in `summary.contract` | Each block as one native CoreText paragraph that glides in on arrival. |

`summaryStep` in `app.contract` says where a summary is: `reading`, `ready`, `asked`, or `blocked`
and `refused` when there is none.

The app needs the grant `browser.automation` to read a page. The script runs in a world of its own
(`sandbox: 'summary'`), so the page's scripts do not see it. On Android WebViews that do not support
isolated JavaScript worlds, `readSummaryPage` in `app.ts` retries the same extraction script in the
default world as a fallback.

### What the script reads

- It takes the element with the most paragraph text among `article`, `main`, `[role="main"]` and
  `[itemprop="articleBody"]`. With less than 400 characters there, it takes the whole body.
- It leaves out the site's own bars (`nav`, `header`, `footer`, `aside`, forms), hidden elements,
  repeated lines, list items of less than 25 characters, and reference marks such as `[12]`.
- A long page keeps its first 12,000 characters and its last 4,000. The middle is left out.
- A picture counts when it is at least 240 by 140 points and not a strip. The page's own picture
  (`og:image`) is the lead picture.
- A link counts when it has a name of 4 to 90 characters and goes to another address. Links inside
  paragraphs of 120 characters or more come first. The model sees the first 14.

### What the model reads

*Agent decision.* The model never writes an address. The prompt lists the page's links as `L1`, `L2`
and its described pictures as `I1`, `I2`. The model writes `[text](L2)` and `![text](I1)`. The app
puts the real address in. An address that the page does not link to stays plain text, so the model
cannot invent a link.

*Agent decision.* The text is cut to fit the model's window. The window keeps 700 tokens for the
answer and 340 for the instructions. The app takes three characters for a token. When that estimate
is above 90% of the room, `measureContextUsage` counts the prompt. When the model still answers that
the prompt is too long (`QuotaExceededError`), the app asks again with 60% of the text, two times at
most.

`[observed]` The simulator's model reported a window of 8,192 tokens (iOS 27.2, 2026-11-29). The
longest prompt the script can make is about 16,000 characters, so the count is rarely needed there.

### Links the model does not write

`[observed]` On two pages the model wrote no `[text](L2)` link. It made the terms bold, and on one
page it wrote bare references such as `[L12]` after a sentence (simulator, 2026-11-29).

*Agent decision.* So the parser adds the links itself, from the page's own link names:

- A bold term that is the name of one of the page's links becomes that link.
- A bare reference is taken out of the text. The link it names counts as cited.
- When the model lists no links at the end, the summary ends with rows for the links its text holds
  or cites, three at most.

*Agent decision.* The model's session stays until the next summary starts. A response is read from
its session, so a summary that is on screen needs it.

### The Markdown

`parseSummary` reads headings, paragraphs, bullet and numbered items, bold, italic, code, links and
pictures. Its unit tests are `tests/summary.test.ts` (`bun test tests/summary.test.ts`).

- The first paragraph is the lead. It is larger than the rest.
- A bullet that is one link becomes a link's row: the site's icon, the link's name and its host.
- A picture on its own line becomes a picture block.
- While the model writes, the unfinished end is not drawn: the last word, an open link, a bare list
  marker. So a word or a link is drawn once, whole. A row never changes its kind.
- Adjacent text of the same style (`bold`, `italic`, `code`, `href`) is coalesced into one inline run
  with whitespace kept outside link underlines and monospace spans, cutting node and FFI volume by
  5–8× compared to per-word runs. Each block keeps a stable id and order (`n`).

## Sheet

The summary is a third state of the bar's middle surface (`sheet == "summary"`), after the search
sheet and the page menu (LLP 0001#sheets). The page menu becomes the summary sheet, at the full
height the screen allows.

*Agent decision.* A summary is kept for its tab and address. Summarize on the same page shows it
again and does not ask the model. A new summary replaces it.

*Agent decision.* A link in the summary opens in the tab that the summary is of, and the sheet
closes.

### Top row

The top row is `SheetField` in the mode `"summary"`. The address stays centered in the top pill
container beside the site's 18-point favicon (`summary-favicon`), bounded clear of the leading and
trailing controls (`left=56`, `right=56`). The redundant host + "Summary" subheader row above the
page title was removed so the website name is not repeated above the title. The page menu's controls
blur out, and the summary's blur in at the same places: Close Summary at the leading side, which
returns to the page menu, and Stop at the trailing side. Stop becomes Summarize Again when the model
is done. The two pictures trade places as the bar's pictures do. `[confirmed]` Nathan Schroeder,
2026-11-30.

### When there is no summary

The sheet shows a message in the summary's place (`SummaryNotice`), tailored to the host platform:

| Case | Message |
| --- | --- |
| Model disabled (iOS / Android) | "Turn on Apple Intelligence in Settings." (iOS) / "Turn on on-device AI in Android settings to summarize pages." (Android) |
| The model is not ready | "The device is still preparing its model." (iOS) / "Downloading Gemini Nano on this device…" (Android) |
| The device or the system has no model | "Summaries are not available" (naming Apple Intelligence on iOS or Gemini Nano / AICore on Android) |
| The page has less than 200 characters of text | "Not enough to summarize" |
| The page cannot be read | "This page cannot be read" |
| The model stopped or declined | "The summary stopped", with Try Again |

## Design

The Paper file has no design for the summary. The sheet uses the design system's tokens only
(LLP 0001#design-system): the neutral palette, Inter, the radii and the spacing steps.

| Part | Type | Colour |
| --- | --- | --- |
| The page's title | 24 points, weight 700 | `color.text` |
| The lead paragraph | 19 points, weight 500 | `color.text` |
| A paragraph, a list item | 17 points, weight 450 | `color.text` |
| A heading | `TypeSm`: 13 points, weight 600, capitals | `color.text-secondary` |
| A link in the text | weight 700, a rule under it | `color.text`, rule `color.text-disabled` |
| A link's row | `TypeBase` over `TypeXs` | `color.text`, `color.text-secondary` |

Each text block renders as one native CoreText `text` paragraph containing style-coalesced inline
`text` runs (`SummaryText`), rather than one wrapped flex box or inline node per word. This preserves
native kerning, wrapping, inline link taps, and accessibility (VoiceOver reads paragraphs and inline
links directly) while cutting the layer tree inside `summaryGlass` from hundreds of word layers down
to one layer per block and a handful of runs per paragraph.

## Motion

The values are in `design.contract` and `gpu/src/lib.rs`. They follow LLP 0001#motion.

| What moves | How |
| --- | --- |
| Sheet content entrance | The wgpu `summaryGlass` surface brings the captured summary sheet upward from the bottom over 780 ms (after a 40 ms fade-in breath; 820 ms total, settling cleanly before `askModel` fires) through a sweeping curved optical glass meniscus: real convex refraction, neutral micro-dispersion, and continuous 26 pt → 0 pt multi-pass Gaussian deblurring. |
| Status loader words | While waiting for the first words, `SummaryStatus` keeps all stage phrases mounted (`Reading page…` → `Analyzing page…` → `Summarizing…` → `Finding key points…` / `Writing summary…`, or `Trimming page to fit…` on retry) alongside a breathing `sparkles` symbol and a real tooling readout (`links`, `images`, `On device`). Tool swaps run a crisp vertical slot roll (`±10 pt`, outgoing 130–170 ms / incoming 180–220 ms) using pure opacity and translate transitions — no `filter: blur(...)` (`BoxFilter`) snapshots, no layout springs inside `summaryGlass`, and no `every(frame)` shimmer loop. |
| Arriving blocks | Each new block (lead, heading, paragraph, bullet, image, link row) enters once with a 260 ms ease-out GPU layer fade and 6-point rise (`segBlockEnter` / `summary-block-in`), with no `BoxFilter` blurs, no per-word inline opacity transparency layers, and no `every(45)` polling timer. As tokens stream into the active block, its single CoreText paragraph updates in place. Reopening a cached summary renders immediately (`animation="none"`) without replaying the entrance. |
| An image skeleton | An angled band of light crosses the picture placeholder every 1.4 seconds, at one speed. |
| A picture | It fades in over its skeleton over 240 ms (pure opacity, avoiding a long scale recapture tail inside `summaryGlass`). |
| Stop and Summarize Again | The two pictures trade places (`PictureIn`, `PictureOut`). |

With Reduce Motion arriving blocks fade in over 180 ms without vertical travel, status words
cross-fade without vertical travel, image skeletons have no band of light, and `summaryGlass` skips
the blur pyramid and replaces the optical rise with a 220 ms opacity fade-in.

*Agent decision.* The text does not scroll by itself while the model writes. A person reads from the
top, and a text that moves under the eye is hard to read.

## Glass

`gpu/` (`exact-browser-gpu`, `gpu/src/lib.rs` and `gpu/src/summary_glass.wgsl`) is a Rust/wgpu
`exact_gpu::Surface` (`summaryGlass`) using `ChildrenMode::Composite { previous: false }`. Exact
runs it natively on Metal (iOS, zero-copy `CARenderer` → `MTLTexture`) and Vulkan (Android,
`RenderNode` → `HardwareBuffer` texture capture), while keeping touches, scrolling, links, and
accessibility active on the overlay. On Web, where DOM children are not captured to a texture,
`summaryGlass` stays transparent so the DOM children render normally.

- **Android Vulkan and fractional DPR parity:** `gpu/src/summary_glass.wgsl` converts premultiplied
  sRGB channels with `srgb_to_linear_ch(p)` directly (matching Exact's `ColorTarget::fragment`
  convention so `*Srgb` Vulkan surfaces never develop bright anti-aliased halos) and clamps
  negative bases in `safe_pow` for Adreno Vulkan drivers. `gpu/src/lib.rs` normalizes the pyramid
  divisor (`base_div = dpr.round().clamp(2.0, 4.0)`) and blur tap spreads by `dpr / base_div` so
  optical bokeh matches iOS across Android fractional and high densities (`2.625×`, `3.5×`, `4.0×`).
  On Android, the `menuWarmed` prewarm canvas uses `opacity=0.004` (because Android's painter skips
  `opacity=0` surfaces as unpainted), `SummaryStatus` uses `-exact-symbol-effect="pulse"` (since
  `"breathe"` is static on Android), and `SummaryPicture` fades its skeleton out via opacity rather
  than relying on `-exact-exit-animation`.

- **Blur pyramid:** Whenever `frame.children_generation` advances or the canvas resizes, six
  separable 9-tap Gaussian passes (5 linear-filtered taps each) build a 3-level blur pyramid
  (starting at 1/3 resolution on 3× Retina displays — 1/3, 1/6, 1/12 — for consistent point-space
  bokeh with 56% less fill-rate and VRAM, and 1/2, 1/4, 1/8 on 1×–2× displays). When only the
  captured `children` texture view updates at the same size (`rebind`), all 6 pyramid `MTLTexture`s,
  uniform buffers, and downstream blur bind groups are reused in place (only level 0's input bind
  group and the compose bind groups rebind). Fullscreen overwrite passes use `LoadOp::DontCare`.
  During the 780 ms entrance sweep, the full pyramid is built and reused across entrance frames.
  Once at rest (`enter_t >= 1.0`), blur passes scissor to the bottom optical band only (~70% less
  blur fill-rate on streaming and scroll updates), and Reduce Motion skips all blur passes. Resting
  and streaming frames redraw on demand when `children_generation` advances rather than spinning
  idle display-link frames while the model generates tokens.
- **Refraction and progressive blur:** `fs_compose` fast-paths pixels in the crisp reading zone
  above the resting bottom lens (`enter_t >= 1.0`) to a single direct texture sample + top fade. In
  the curved lens and during entrance, it samples the sharp children and 3 blur levels continuously
  along a symmetric convex lens displacement (monotonic vertical curve + quadratic onset horizontal
  dome magnification so upright text never shears into fake italics), with whisper-subtle neutral
  crown-glass micro-dispersion along the curved bevel and content-aware Fresnel specular light. When
  the bottom of the sheet is empty, no fog or bar is drawn.
- **Scrolling:** `summaryGlass` spans the full height of `SheetShell` plus the sheet's 44 pt bottom
  overhang behind the floating URL container (`SheetField`), with `padding-top=86` on the inner
  `scroll` so resting content starts at `y = 94 pt` untouched. At the bottom, refracted and blurred
  content overflows cleanly through the bottom safe area behind the home indicator all the way off
  the bottom edge of the screen without clipping. At the top, scrolled content glides cleanly behind
  the URL pill and fades linearly to transparent across the URL container zone (`92 pt → 38 pt`,
  with zero abrupt cutoff below the pill and zero bleed above it).
- **Prewarm:** 420 ms after the page menu opens (`menuWarmed`, strictly after its 270 ms opening
  transition finishes and `FrameClock` is idle), a 2×2 invisible prewarm surface (`run = -1`,
  `ChildrenMode::Composite` with a 2×2 child box) loads `ExactGpu`, initializes `Shadow.shared` /
  `CARenderer`, and caches the compiled `RenderPipeline`s on the device (`SharedPipelines`, cleared
  on `device_lost`), so neither opening the page menu nor tapping Summarize stalls on cold GPU
  setup.

## Timing

`[observed]` Simulator "exact-browser-summaries" (iPhone 17 Pro Max, iOS 27.2), display recordings
and the app's journal log, 2026-11-29 / 2026-11-30:

- The first version read the page and started the model in one step at the press. That step took
  0.75 s (`languageModelAvailability` 0.37 s, `measureContextUsage` 0.14 s) and froze the entrance.
- Now `languageModelAvailability()` is deferred (`deviceChecked`) until `askSummary` fires 850 ms
  after `pageRead` (or when `pageRead` fails, to report unavailability ahead of unreadable errors),
  and `summaryDoc` is gated `when job != ""` and memoized for identical inputs. Cold launch never
  touches Foundation Models or boots `app.ts`, dropping simulator cold launch `timeToInteractive`
  from `574–910 ms` to `145–154 ms` (release build `145.0–148.3 ms`, `timeToFirstRender`
  `61.6–65.0 ms`), and opening the page menu never pays the ~340–370 ms synchronous main-thread
  availability IPC. The view passes the model's window to `startSummary`, so data code does not ask
  for availability.
- With the wgpu `summaryGlass` surface driving frames directly and prewarmed on the page menu, the
  temporary `entranceFrames` workaround was removed.
- `[observed]` Live Apple Intelligence `perf frames live` benchmarks on the simulator
  (`iPhone18,2`, iOS 27.2, 60 Hz, 2026-11-30) before and after removing `BoxFilter` blurs,
  coalescing inline CoreText runs, eliminating the `every(frame)` shimmer and `every(45)` reveal
  timers, scissoring resting blur passes to the bottom lens, and scaling 3× pyramids to 1/3 res:
  - Entrance sweep: `48.54 FPS` (10/53 missed, max work `96–192 ms`) → `57.8–58.9 FPS` (1–2 missed,
    max work `21.5–23.0 ms`).
  - Streaming & completion: `51.88 FPS` (18/133 missed, max work `192–384 ms`, 52 frames still
    ticking post-stream) → `60.00 FPS` (0/75 missed on steady stream, p99 frame time `16.5–17.0 ms`,
    max work `24–48 ms`, `0` idle frames post-stream).
  - Reopening a cached summary & editing address from summary: `59.2–60.0 FPS` (0 missed).
  - State/DOM epochs through full summary: `766` → `44` (~94% fewer); summary body nodes: `~300` →
    `44`.
- `[observed]` Under Exact `pin-89c09a3`, resizing an existing multi-line CoreText `text` view's
  frame height inside a `ChildrenMode::Composite` canvas (`summaryGlass`) left `Shadow` capturing
  that paragraph blank. Fixed upstream in `expo/exact#2421` (included in Exact `27060944f`), so
  `SummaryText` paragraphs update in place without a remount workaround.
- The first words came ~3.5–4 s after the press. Apple Intelligence ran in the simulator booted
  with SimSlim and `--except siri`, which keeps the Siri and Intelligence services.

`[observed]` Two things made a recording wrong. Under `bun exact.mjs agent ios`, the display did not
show the motion between clock steps. With an `agent-device` session open, XCTest read the app's
accessibility tree every 45 ms, and the display stopped for about 0.5 s after a press. The
recordings above were made with neither: a temporary task in `app.contract` pressed the controls.

## Checks

- `bun test tests/summary.test.ts`: the parser and the prompt.
- `app.test.contract`: Summarize opens the sheet, Close Summary returns to the menu, and a summary is
  kept for its page. A test cannot script the model's reply (`[observed]` Exact,
  `docs/contract-for-agents.md`: a `*.test.contract` cannot set an extension's substitute).
- Agent drives with a scripted reply (`prefer extension language-model.responses=…`), 2026-11-29:
  the text streams, a reopened summary does not ask the model again, Summarize Again asks it, Stop
  keeps the text so far, and a link's row opens its page in the tab. A scroll of the summary needs
  `--touch platform`: the drive's own drag did not scroll the list.

## Not done

`TODO.md#summaries` lists what is missing.
