# Browser chrome verification

Date: 2026-11-29

## Build

- Exact revision: `89c09a35f`
- Contract build: `EXACT=/tmp/exact-ref bun exact.mjs contract build app.contract --json` exited 0. It reported existing `forma-icon-not-template` warnings.
- The menu icon token uses Apple’s `text.menu` SF Symbol with the three-line SVG fallback.
- Command: `EXACT=/tmp/exact-ref bun exact.mjs ios --sim BF6E5559-A5CC-404E-9DC1-992D5BA22CD0 --rebuild --json`
- Result: exit 0, development app installed on `Exact parity evidence 1129` (`BF6E5559-A5CC-404E-9DC1-992D5BA22CD0`)

## SimSlim

- Target was booted with `simslim-agent-boot`.
- `simslim status`: 173/173 managed launchd labels disabled.
- `simslim measure`: 1.94 GB memory footprint.

## Interactions

- Browse screenshot shows the menu icon at the left of the URL, reload at the right, and plus on the outer right.
- Tapping the menu icon at `(94, 816)` opened the page menu. The accessibility result exposed Back, Forward, Copy Link, Reload, Find on Page, Page Zoom, and Close Tab.
- Tapping the menu hit edge at `(73, 816)` opened the same page menu, verifying the menu hit slop.
- Tapping the reload hit edge at `(331, 816)` settled with the browse page and controls unchanged.
- Tapping plus at `(367, 816)` opened the search field. Filling `example.com` and pressing Return created a second tab, shown in `new-tab-result.png`.

The verification simulator was shut down with `agent-device close --shutdown` after capture.

## Lighter icon pass

- Rebuilt the same pinned iOS simulator after changing the browser-bar menu, reload, and plus symbols to regular 400 weight. The SVG fallbacks now use 1.6, 1.8, and 2.0 point strokes respectively.
- Contract build still exits 0 with the existing `forma-icon-not-template` warnings.
- [Browse screenshot with the lighter controls](browse-thinner-400.png) shows the `text.menu` icon at the left of the URL pill, the reload icon at the right, and the lighter plus on the outer right.
- Tapping the menu edge at `(73, 816)` still opens the page menu, and tapping the reload edge at `(331, 816)` leaves the browse page active. Tapping the outer plus at `(367, 816)` still opens the new-tab search sheet, shown in [new-tab-thinner-400.png](new-tab-thinner-400.png).

## Automated verification

- `EXACT=/tmp/exact-ref bun exact.mjs verify` completed with 26 web contract tests passed and 0 failed. The contract verification phase reported 0 findings.
- The verify report still lists 70 advisory findings from the existing app, including the known SVG template warnings and accessibility checks. None failed a test.
