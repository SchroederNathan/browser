# LLP 0000: Exact Browser

**Type:** Explainer
**Role:** Root
**Status:** Draft
**Systems:** App
**Author:** Claude (not yet reviewed by a maintainer)
**Date:** 2026-11-25

Provenance: `[observed]` names where a fact was seen. `[confirmed]` names the person who stated it and
the date. A line marked *Agent decision* is a choice the agent made while it built the feature. No
maintainer has ratified an agent decision.

## Summary

Exact Browser is a mobile web browser for iPhone, iPhone Duo, and Android. It is an
[Exact](https://github.com/expo/exact) app. `[observed]` `README.md`, `app.json`.

## Where things are

| File | What it holds |
| --- | --- |
| `app.contract` | The root view: pages, the bar, the tab grid, and every action |
| `sheets.contract` | The search sheet, the page menu, and Android's floating Find on Page bar |
| `summary.contract` | The summary sheet: its blocks, its pictures and its skeletons |
| `tabs.contract` | The `Tab` record, a tab's card, and one page of the tab pager |
| `address.contract` | Address helpers and a site's icon |
| `design.contract` | Type, motion and surface styles |
| `icons.contract` | Draws a native symbol (`symbol:<role>` or Forma `symbol:icon.<name>` pairing SF Symbols with Material SVGs in `assets/icons/`) |
| `app.forma` | Colour, radius, spacing, and cross-platform icon tokens |
| `app.ts` | The data module: page reading, on-device summarization, and Android native ops |
| `summary.ts` | The script that reads a page, the prompt, and the Markdown parser |
| `gpu/` | The Rust/wgpu optical progressive-blur and refraction surface (`summaryGlass`) for the summary sheet (Metal on iOS, Vulkan on Android) |
| `modules/apple/` | Native iOS code for WebViews (`PageHatch.swift`), two-finger pinch (`PinchHatch.swift`), and Duo vertical bar (`WindowHatch.swift`) |
| `modules/android/` | Native Android code for WebViews, Find on Page, Desktop Site, tab captures (`PageRegistry.kt`, `Module.kt`, `Hatches.kt`), and two-finger pinch (`PinchHatch.kt`) |
| `app.test.contract` | Behavior tests |
| `TODO.md` | Controls that are on screen but do nothing yet |

## Subsystems

- **The browser's chrome**: the bar, its two sheets, and the tab grid. See LLP 0001.
- **Pages**: one `iframe` for each tab, in the `persist:browser` partition. See LLP 0001#pages.
- **Page summaries**: Summarize in the page menu, written by the device's own model. See LLP 0003.
- **The design system**: `app.forma` and `design.contract`. See LLP 0001#design-system.

## Constraints

- The design source is the Paper file "iOS Browser MVP". It has four iPhone screens, a design
  system page, and sixteen iPhone Duo screens. `[observed]` Paper file, 2026-11-25.
- CI builds with Exact at the commit that `eas.json` names in `EXACT_REF`. `[observed]` `eas.json`,
  `.ci/prepare-native.sh`.
