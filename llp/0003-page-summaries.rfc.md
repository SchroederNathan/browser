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
writes it, so the page's text does not leave the device. The first model is Apple Intelligence. The
summary is Markdown. It comes into the sheet word by word while the model writes, with pictures and
links of the page.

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
| Make blocks | `summaryDoc` in `app.ts`, `parseSummary` in `summary.ts` | The Markdown so far becomes blocks of words. |
| Draw | `SummarySheet` in `summary.contract` | The blocks, a word at a time. |

`summaryStep` in `app.contract` says where a summary is: `reading`, `ready`, `asked`, or `blocked`
and `refused` when there is none.

The app needs the grant `browser.automation` to read a page. The script runs in a world of its own
(`sandbox: 'summary'`), so the page's scripts do not see it.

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
- Every part has a place in one order (`n`). The view shows the parts whose place is below
  `revealed`.

## Sheet

The summary is a third state of the bar's middle surface (`sheet == "summary"`), after the search
sheet and the page menu (LLP 0001#sheets). The page menu becomes the summary sheet, at the full
height the screen allows.

*Agent decision.* A summary is kept for its tab and address. Summarize on the same page shows it
again and does not ask the model. A new summary replaces it.

*Agent decision.* A link in the summary opens in the tab that the summary is of, and the sheet
closes.

### Top row

The top row is `SheetField` in the mode `"summary"`. The address stays where the page menu has it.
The page menu's controls blur out, and the summary's blur in at the same places: Close Summary at the
leading side, which returns to the page menu, and Stop at the trailing side. Stop becomes Summarize
Again when the model is done. The two pictures trade places as the bar's pictures do.

### When there is no summary

The sheet shows a message in the summary's place (`SummaryNotice`):

| Case | Message |
| --- | --- |
| Apple Intelligence is off | "Turn on Apple Intelligence in Settings." |
| The model is not ready | "The device is still preparing its model." |
| The device or the system has no model | "Summaries are not available" |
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

A screen reader hears a block as one text (`aria-label` on the block). The words are hidden from it.

## Motion

The values are in `design.contract` and `gpu/src/lib.rs`. They follow LLP 0001#motion.

| What moves | How |
| --- | --- |
| Sheet content entrance | The wgpu `summaryGlass` surface brings the captured summary sheet upward from the bottom over 1.05 s (after a 50 ms fade-in breath) through a sweeping curved optical glass meniscus: real convex refraction, neutral micro-dispersion, and continuous 26 pt → 0 pt multi-pass Gaussian deblurring. |
| Status loader words | While waiting for the first words, `SummaryStatus` keeps all stage phrases mounted (`Reading page…` → `Analyzing page…` → `Summarizing…` → `Finding key points…` / `Writing summary…`, or `Trimming page to fit…` on retry) alongside a breathing `sparkles` symbol and a real tooling readout (`links`, `images`, `On device`). Tool swaps run a staggered optical blur-dissolve vertical roll (`±12 pt`, `blur(4px)`, `scale 0.97`, outgoing 170–240 ms / incoming 35–45 ms stagger over 220–320 ms) so outgoing and incoming phrases stay vertically separated with zero glyph collision, followed by a delayed counter-translated `mask-image` silver shimmer beam sweeping cleanly across native CoreText. |
| A word | It is drawn clear, blurred 4 points and 6 points low. It comes into view over 320 ms on the smooth ease-out. |
| The pace of the words | Every 36 ms the count of shown parts grows by one, or by a fourteenth of the parts that wait. The text is steady while the model writes in bursts. |
| What is below the lead picture | The picture arrives when the page is read. What is below it moves down on `-exact-spring(300, 30, 1)`. |
| An image skeleton | An angled band of light crosses the picture placeholder every 1.4 seconds, at one speed. |
| A picture | It fades in over its skeleton in 380 ms and settles from 1.03 of its size. |
| Stop and Summarize Again | The two pictures trade places (`PictureIn`, `PictureOut`). |

With Reduce Motion a word fades in 200 ms and does not move or blur, status words cross-fade without
vertical travel or the shimmer beam, image skeletons have no band of light, and `summaryGlass`
replaces the optical rise and blur with a 220 ms opacity fade-in.

*Agent decision.* The text does not scroll by itself while the model writes. A person reads from the
top, and a text that moves under the eye is hard to read.

## Glass

`gpu/` (`exact-browser-gpu`, `gpu/src/lib.rs` and `gpu/src/summary_glass.wgsl`) is a Rust/wgpu
`exact_gpu::Surface` (`summaryGlass`) using `ChildrenMode::Composite { previous: false }`. Exact
runs it on wgpu/Metal natively (zero-copy `CARenderer` → `MTLTexture` capture of the live `scroll`
and `SummarySheet` subtree, while keeping touches, scrolling, links, and accessibility active on
the overlay). On Web, where DOM children are not captured to a texture, `summaryGlass` stays
transparent so the DOM children render normally.

- **Blur pyramid:** Whenever `frame.children_generation` advances or the canvas resizes, six
  separable 9-tap Gaussian passes (5 linear-filtered taps each) build a 3-level blur pyramid
  (1/2, 1/4, and 1/8 resolution). Static frames reuse the cached pyramid with a single composite
  pass, and resting frames return `false` from `render()` for zero idle GPU cost.
- **Refraction and progressive blur:** `fs_compose` samples the sharp children and 3 blur levels
  continuously along a symmetric convex lens displacement (monotonic vertical curve + quadratic
  onset horizontal dome magnification so upright text never shears into fake italics), with
  whisper-subtle neutral crown-glass micro-dispersion along the curved bevel and content-aware
  Fresnel specular light. When the bottom of the sheet is empty, no fog or bar is drawn.
- **Scrolling:** `summaryGlass` spans the full height of `SheetShell` plus the sheet's 44 pt bottom
  overhang behind the floating URL container (`SheetField`), with `padding-top=86` on the inner
  `scroll` so resting content starts at `y = 94 pt` untouched. At the bottom, refracted and blurred
  content overflows cleanly through the bottom safe area behind the home indicator all the way off
  the bottom edge of the screen without clipping. At the top, scrolled content glides cleanly behind
  the URL pill and fades linearly to transparent across the URL container zone (`92 pt → 38 pt`,
  with zero abrupt cutoff below the pill and zero bleed above it).
- **Prewarm:** While the page menu is open (`sheet == "menu"`), a 2×2 invisible prewarm surface
  (`run = -1`, `ChildrenMode::Overlay`) loads `ExactGpu` and caches the compiled `RenderPipeline`s
  on the device (`SharedPipelines`, cleared on `device_lost`), so tapping Summarize enters at full
  frame rate with zero cold-compile stall.

## Timing

`[observed]` Simulator "exact-browser-summaries" (iPhone 17 Pro Max, iOS 27.2), display recordings
and the app's journal log, 2026-11-29 / 2026-11-30:

- The first version read the page and started the model in one step at the press. That step took
  0.75 s (`languageModelAvailability` 0.37 s, `measureContextUsage` 0.14 s) and froze the entrance.
- Now the page is read at the press, and `askModel` starts the model 850 ms after `pageRead`
  (~1.0 s after the press), once the wgpu entrance sweep is nearly settled. The view passes the
  model's window to `startSummary`, so data code does not ask for availability.
- With the wgpu `summaryGlass` surface driving frames directly and prewarmed on the page menu, the
  temporary `entranceFrames` workaround was removed. Recordings on 2026-11-30 showed zero missed
  frames across the entire 1.05 s entrance sweep from press to model start.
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
