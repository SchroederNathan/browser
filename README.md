# Exact Browser

A mobile web browser built with [Exact](https://github.com/expo/exact).

You can browse by opening the app directly. Default-browser registration is off until Apple approves
the managed browser entitlement and the distribution profile includes it.

## What is here

The browser's chrome follows the Paper file "iOS Browser MVP": a Liquid Glass bar over the page, a
search sheet, a page menu, and a tab grid, for iPhone, iPhone Duo, and Android.

- `app.contract`, `sheets.contract`, `tabs.contract`, `address.contract`: the views and actions.
- `summary.contract`, `summary.ts`, `app.ts`: page summaries, written on the device (Apple Intelligence on iOS, Gemini Nano on Android).
- `app.forma`, `design.contract`, `icons.contract`, `assets/icons/`: the design system and cross-platform SF/Material icon tokens.
- `modules/apple/`, `modules/android/`: native WebView hatches, Find on Page, Request Desktop Site, tab captures, and two-finger pinch to tabs.
- `llp/`: design decisions. Start at `llp/0000-exact-browser.explainer.md`.
- `TODO.md`: controls that are on screen but do nothing yet.

## Develop

Set `EXACT` to an Exact checkout at the commit in `eas.json` (`EXACT_REF`), then:

```sh
bun exact.mjs web            # web dev loop
bun exact.mjs ios --run      # iOS Simulator
bun exact.mjs android        # build and install Android APK
bun exact.mjs test ios       # iOS tests
bun exact.mjs test android   # Android tests
bun exact.mjs verify android # Android static and runtime verification
bun exact.mjs test ios tests/pinch.test.contract --touch platform  # two-finger page gesture
bun exact.mjs test web       # web tests
bun test tests/summary.test.ts  # the summary's Markdown parser and prompt
cargo test --manifest-path gpu/Cargo.toml  # summaryGlass wgpu shader checks
bun tests/desktop-site.mjs --sim <udid>  # check the user agent received by a local site
```

## Release

Each push to `main` builds the iOS app on EAS and submits it to TestFlight (`.eas/workflows/testflight.yml`).
Android production bundles build via `.eas/build/eas-android.yml`.
