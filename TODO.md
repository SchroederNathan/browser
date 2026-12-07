# TODO

Controls and behavior that the design shows but the app does not do yet. Each control is on screen
and has a `testId`. Its code has a `TODO(TODO.md#<section>)` comment.

When you build one of these:

1. Replace the `later` action on the control with its own action.
2. Remove the item from this file and remove the `TODO` comment.
3. Add a test to `app.test.contract`.

When you add a control that does nothing yet, add it here in the same form.

## Voice search

Design: Paper "02 Search", the microphone in the search field. It shows while the field is empty.
While the field holds text, the clear button (`clear`) is in its place.

- [ ] `voice` (`sheets.contract`, `SearchSheet`): start dictation and write the result to the field.
  Exact has `@exact/speech-recognition`. The app must ask for the microphone and speech permissions.

## Page menu

Design: Paper "03 Page Menu". Code: `sheets.contract`, `MenuSheet`.

- [ ] `menu-pin`, Pin Tab: keep a tab at the start of the grid. `BrowserTab` (`tabs.contract`) needs a `pinned` field.
- [ ] `menu-reader`, Reader Mode: show the page's article text only.
- [ ] `menu-translate`, Translate: translate the page. Exact has `@exact/translation`.

These page menu controls work now: Back, Forward, Copy Link, Reload, Share, Close Tab, Page Zoom,
Summarize, and Site Settings → Reset Zoom. Site permissions and data management are not implemented.
On iOS and Android, Find on Page and Request Desktop/Mobile Site also work on the current tab.

## Summaries

Summarize works on devices with Apple Intelligence (iOS) or Gemini Nano (Android) via `@exact/language-model` (LLP 0003). Code: `summary.contract`,
`summary.ts`, `app.ts`, `gpu/`.

- [ ] A design in the Paper file. The summary sheet has none: it uses the design system's tokens.
- [ ] A fallback model for devices without Apple Intelligence or Gemini Nano. The sheet explains that
  summaries are unavailable on those devices.
- [ ] A long page. The model reads the start and the end of the page; the middle is left out.
- [ ] Keep a summary across launches. A summary is state in memory now, and only the newest is kept.
- [ ] Open a link of the summary in a new tab. A press opens it in the summary's tab now.
- [ ] Select and copy the summary's text. Blocks render as native paragraphs now, without text selection enabled yet.

## Private tabs

Private tabs work: the left page of the pager above the tab grid (`app.contract`, `tabs.contract`).

- [ ] A design for the private page and for a private page's bar. Both look like the regular ones now.
- [ ] Decide what a private tab keeps. On iOS its frame uses the ephemeral partition `private`. On
  Android, when `page.iframePartition` is supported, private tabs use `persist:private` and call
  `clearSiteData` when the last private tab closes; older Android WebViews without profile support
  fall back to unpartitioned frames. No recent entry and no site icon is kept for private tabs.

## Tabs

- [ ] Keep the tabs across launches. `tabs` is state in memory now. Records need a source in `app.ts`
  (`bun exact.mjs contract vocab files-and-grants`).
- [ ] Delete a tab's snapshots from `app:/cache` when the tab closes. Each tab has at most two files,
  `tab-<id>-0.png` and `tab-<id>-1.png`.
- [ ] Reorder tabs by drag in the grid.
- [ ] When the Duo unfolds while the grid shows, the pager lands on the private page: `pagerStart`
  holds the old screen's width.

## Search sheet

- [ ] Suggestions while the person types. The sheet shows the four newest recent entries now.
- [ ] Favorites. The second design pass removed the site tiles from the sheet.
- [ ] Let the person clear the recent entries.
- [ ] Let the person choose the search engine. `addressOf` in `address.contract` uses Google.
- [ ] A pull on the search field does not move the sheet: the field keeps its own drags. A pull
  anywhere else on the sheet moves it.

## Pages

- [ ] Show a load error page or banner when a load fails (`navigateerror` currently clears the load progress bar).
- [ ] Before iOS 26, a page's fixed bottom content stays under the bar. On iOS 26 and later it sits
  above the bar (`modules/apple/PageHatch.swift`). On Android, `modules/android/PageRegistry.kt`
  injects bottom scroll clearance CSS (`scroll-padding-bottom` / `padding-bottom`).
- [ ] Cleartext `http://` pages in Android WebViews: Exact's Android shell targets SDK 36 without
  `usesCleartextTraffic`, so Android WebViews refuse cleartext `http://` URLs until Exact exposes a
  manifest opt-in for browsers.
- [ ] Downloads. A frame reports one with `download=`; there is no handler now.

## Default browser

- [ ] Request Apple approval for the managed `com.apple.developer.web-browser` entitlement and use an
  approved provisioning profile for distribution builds. Then re-enable `host.ios.webBrowser` and test
  opening HTTP/HTTPS links from another app. The routing is already implemented.

## Design system

- [ ] A dark theme. The Paper design system has a light scheme only, so every colour in `app.forma`
  is `scheme=fixed`.
- [ ] Dynamic Type. The design gives type sizes in points, and the bar and rows have fixed heights,
  so text does not grow with the system text size.
- [ ] Contrast. "Close Tab" (`red-600`, `#e7000b`, on `neutral-200`, `#e5e5e5`) measures 3.79:1;
  body text needs 4.5:1. White on `red-600` (the Close All button) measures 4.77:1.
