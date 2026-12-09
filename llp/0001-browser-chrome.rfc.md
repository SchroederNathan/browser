# LLP 0001: The browser's chrome

**Type:** RFC
**Status:** Draft
**Systems:** App
**Author:** Claude (not yet reviewed by a maintainer)
**Date:** 2026-11-25
**Related:** LLP 0000

Provenance: `[observed]` names where a fact was seen. `[confirmed]` names the person who stated it and
the date. A line marked *Agent decision* is a choice the agent made while it built the feature. No
maintainer has ratified an agent decision.

## Summary

A page fills the screen. Three Liquid Glass surfaces sit over it at the bottom: the tabs button, the
address pill, and the page menu button. The same three surfaces become the search sheet, the page
menu, and the tab grid's controls. They are never replaced, so one spring carries each surface
between its states.

## Requirements

These come from the request. `[confirmed]` Nathan Schroeder, 2026-11-25.

1. The bar's buttons and containers, and the sheets' backgrounds, are Liquid Glass.
2. A press on the address pill morphs the pill into the search sheet. The address moves to the
   field, the field takes focus, and all of its text is selected.
3. A press on the three-line menu icon at the left of the address pill morphs the pill into the
   page menu in the same way.
4. While a sheet grows, the two side buttons leave the screen, each on its own side. They use the
   same animation value as the sheet.
5. The tabs button shows the two most recent tabs.
6. A press on the tabs button shrinks the page into its card in the tab grid. The side buttons'
   icons blur and fade into the grid's icons. The pill shrinks, its address blurs and fades into a
   plus icon, and its background fades to black.
7. In the grid, the plus button opens a new tab and the search sheet grows out of the plus button.
   The left button closes all tabs after an alert asks. The check mark returns to the page it came
   from. A press on a card opens that tab. Each of these is a shared element transition. (The
   alert is the app's own now: see "Close all".)
8. A card has the aspect ratio of the device's current layout.
9. The app follows the Paper design system, and the code has a design system.
10. Unbuilt controls are kept off screen so no non-functional buttons ship (App Store Guideline 2.1).
    `TODO.md` tracks planned features (`voice`, `menu-reader`, `menu-translate`) until built. Pin Tab
    (`menu-pin`) is implemented and keeps pinned tabs at the start of the grid.

These come from the second request. `[confirmed]` Nathan Schroeder, 2026-11-25.

11. The layer behind an open sheet is darker, so the sheet stands apart from the page. It was
    first asked for with a blur; the third request removed the blur.
12. Icons are SF Symbols.
13. Private tabs and regular tabs are a pager: a swipe goes between them, and a press on the other
    segment makes the same transition.
14. An icon beside text is aligned to the text by eye, for example the lock beside the address.
15. The search sheet has no site tiles. A recent entry that is a page shows the site's icon; one
    that is a search shows the search symbol.
16. Transitions follow "4 principles of transition" (Jakub Antalik, Interfaces issue 16).

These come from the request of 2026-11-26. `[confirmed]` Nathan Schroeder, 2026-11-26.

17. Words typed in the field, with spaces, open a Google search. The field is not for an address
    only.
18. While the field holds text, its trailing control is a clear button in place of the microphone.
19. A sheet's content stays clear of the side safe areas, for example the status rail of the folded
    iPhone Duo. The sheet keeps its box, and its content is inset.
20. The control above the tab grid has padding between it and the top of the screen on every
    device.
21. Each of the two cards in the tabs button has a shadow, so a white snapshot can be seen over a
    white page.
22. A bar surface changes colour by a fade over its whole shape. No edge of a colour moves across
    it.
23. The search sheet grows out of the pill at once and without a stop, as the page menu does.
24. A press on the address in the page menu turns the menu into the search sheet. The address
    moves to the field, Back and Forward leave to the leading side, and Copy Link and Reload give
    way to the field's own control.
25. A pull down closes a sheet. A press beside the sheet still closes it.
26. The bar is over the page at every moment of the flight between a page and its card.
27. A page shows under the bar as it scrolls, also when the page has a fixed bar or a toast at its
    bottom edge.

These come from the second request of 2026-11-26. `[confirmed]` Nathan Schroeder, 2026-11-26.

28. A page is the full width of the screen on the iPhone Duo. The Duo's vertical bar is off.
29. Where the sheet is narrower than the screen, the side buttons leave downward when a sheet
    opens. Where the sheet is the full width, they leave to the sides.
30. Every sheet is attached to the bottom of the screen, also on the unfolded Duo. Its content
    scrolls. A pull up makes it as tall as the screen allows. What takes focus stays above the
    keyboard.
31. A change of the screen's size (a fold, an unfold, a turn) closes an open sheet.

These come from the request of 2026-11-26 about the close-all button. `[confirmed]` Nathan
Schroeder, 2026-11-26.

32. A press on the close-all button shows the app's own alert, as a reference screen recording
    does. The cards of the tabs in view fly into a group as shared elements.
33. The motion follows the recording, checked frame by frame.
34. The alert's Close button is an interactive glass surface, as the bar's surfaces are. It does
    not animate a scale of its own. The whole button swells under a finger, not only its content.
    Nathan Schroeder, 2026-11-27.
35. The trash can has a trash can's shape, with shading and a blur like the recording's, and none
    of its lines are cut off. The danger red is vivid, not washed out. Nathan Schroeder, 2026-11-27.

These come from the request of 2026-11-29. `[confirmed]` Nathan Schroeder, 2026-11-29.

36. The browse bar's outer right control is a plus that opens a new tab. The address pill has a
    three-line menu control on its left and a refresh control on its right. These controls have
    touch targets with hit slop.

These come from the request of 2026-11-30. `[confirmed]` Nathan Schroeder, 2026-11-30.

37. Refreshing the page shows a loading bar along the bottom edge of the searchbar container,
    spanning its entire width.

These come from the request of 2026-12-01. `[confirmed]` Nathan Schroeder, 2026-12-01.

38. Going to the close-all alert fades the background to solid white (`#ffffff`, no transparency)
    rather than semi-transparent white.

These come from the request of 2026-12-05. `[confirmed]` Nathan Schroeder, 2026-12-05.

39. All rounded rectangles use continuous corner curves (`corner-shape="-exact-continuous"`).

These come from the request of 2026-12-08. `[confirmed]` Nathan Schroeder, 2026-12-08.

40. Close All transitions every tab visible on screen (not capped at five), uses a subtler arc into
    the bin (`lift = round(binH * 0.14)`, ~27 pt) following "4 principles of transition"
    (`smooth-ease-out` `cubic-bezier(0.22, 1, 0.36, 1)` on entrances, `ease-out`
    `cubic-bezier(0, 0, 0.2, 1)` on faster exits, subtle `0.98 -> 1` modal scale, and restrained
    `-exact-spring(280, 24, 1)` bin landing), blurs the background smoothly as it fades away, and
    fades to the tabs screen background color (`color.surface`, `#f5f5f5`).
41. All buttons on the bottom bars use interactive Liquid Glass so they morph and swell under a
    press.
42. Tab cards use the three-layer subtle border-shadow (`shadow.card`, with darker hover and
    dark-mode variants).
43. Swapping icons (such as the bottom bar's left and right buttons between browsing and the tab
    grid, the middle plus icon, and sheet trailing icon pairs) use the `transitions.dev`
    `icon-swap` animation (`250ms ease-in-out`, scaling between `0.25` and `1` with symmetric
    opacity and 2 px blur on GPU-composited hosts, and instant swaps under Reduce Motion).

## Design system

The Paper page "Browser Design System" (Tailwind neutral, Inter, v0.1) gives a palette, eight
semantic roles, five type sizes, six radii and seven spacing steps. `[observed]` Paper file.

- `app.forma` holds the palette, the roles, the radii and the spacing as tokens. A view names a
  token (`color="color.text"`), not a value.
- `design.contract` holds type, motion and surface styles. A view takes one with `class=`.
- Every rounded rectangle uses Apple's continuous corner curve (`corner-shape="-exact-continuous"`,
  requirement 39): open sheets (`bar-middle-surface` while open), tab cards and flights (`TabCard`,
  `TabFlightCard`, `TabFace`, `CardIn`, `CardBack`, `Fly`), grouped surfaces (`Group`), menu tiles,
  the Page Zoom stepper, summary pictures, favicons, tabs-button thumbnails, and the tab-count
  badge. Full capsules (`radius.full`, closed `bar-middle-surface`) and circles (`bar-left`,
  `bar-right`) stay `round` so their ends remain half-circles on every host and their
  shadows and surface clips match their layer geometry on iOS (`CALayer.cornerCurve = .continuous`
  already bends to half-circles at `r = h/2`, whereas Exact's outline clamps `-exact-continuous` at
  `apple_radius_limit` and CSS `superellipse(1.6)` squares off pills and circles on the web).
- Icons are native symbols drawn through `icons.contract`, sized as a font size (requirement 12):
  Exact's built-in symbol roles (`symbol:<role>`, which draw SF Symbols on Apple and Material
  Symbols on Android) wherever a role exists, and `app.forma` `icons` tokens (`symbol:icon.<name>`,
  pairing each Apple SF Symbol with its matching 24px Material Symbols Outlined template SVG in
  `assets/icons/`) otherwise so Apple, Android, and Web all render crisp native-style glyphs.
- `assets/fonts/InterVariable.ttf` is Inter, under the SIL Open Font License.

*Agent decision.* Every colour token is `scheme=fixed`. The design has a light scheme only. A dark
theme needs a design first (`TODO.md`).

*Agent decision.* An element takes one `class`, so a style that needs two jobs is one combined style
(`BarGrow` is glass and a spring). `[observed]` The compiler refuses a second `class`.

### Optical alignment

A row centres an icon on its text's line box. For Inter that centre is the middle of the capital
letters, so an icon beside a capitalised label (a page menu row) needs no change. Lowercase letters
sit lower: the middle of the x-height is about 0.09 em below the line's centre, 1.5 points at
17-point type. So an icon beside lowercase text (the lock beside the address) moves down 1 point
(`BesideLowercase`). `[observed]` At three pixels a point on the simulator, the lock's base then
sits on the address's baseline and its top is between the x-height and the capitals.

## Motion

Motion follows "4 principles of transition" (requirement 16). The values are in `design.contract`.

| Principle | Here |
| --- | --- |
| Duration follows size and frequency | An icon swap takes 250 ms symmetrically (`SwapSlot`). A label takes 150 to 220 ms. The full-screen tab flight expands into a page over `400 ms` and zooms out to its card over `360 ms`. |
| An entrance is longer than its exit | Sheet content enters over 210 ms (after a 20 ms delay) and leaves over 120 ms. The scrim enters over 240 ms and leaves over 200 ms. Chrome grows over `270ms cubic-bezier(0.22, 1, 0.36, 1)` and returns over `250ms cubic-bezier(0.22, 1, 0.36, 1)`. Full-screen tab flight enters over `400ms` and exits to its card over `360ms`. Stacked icon swaps (`SwapSlot`) run symmetrically over `250ms ease-in-out` so both icons cross cleanly at the midpoint. |
| Entrances and exits ease out | Entrances and card flights use `smooth-ease-out` (`cubic-bezier(0.22, 1, 0.36, 1)`). Exits use `ease-out` (`cubic-bezier(0, 0, 0.2, 1)`). Symmetric icon swaps use `ease-in-out`. |
| A morph settles without bounce | Both chrome transition curves settle without overshoot and finish cleanly before keyboard focus runs. |
| Scale follows size, inversely | Swapped icons (`SwapSlot`) shrink to `0.25` and bloom to `1`. The address scales from `0.9`. Sheet content does not scale. |
| Movement shows where a thing comes from | Sheet content rises 8 points. A sheet grows out of the pill that opens it, and a page shrinks into its own card. |

## One spring

Each bar surface uses `BarSurface`. The `chromeSpring` primitive supplies its layout transition
and the pull wrapper's release transition, so the two cannot settle at different speeds.
While the finger is down the wrapper tracks it directly. Reduce Motion skips both springs.

The side buttons leave the screen by layout, not by a transform. Where the sheet is the full
width, their `left` becomes a value past the screen's sides. Where the sheet is narrower than the
screen (the regular layout), their `bottom` becomes a value below the screen, so they do not cross
the whole width (requirement 29). So the sheet's growth and the buttons' exit are the same
transition with the same value (requirement 4).

`[observed]` On the iPhone 17 Pro Max simulator (iOS 27.2) the three surfaces move together and the
sheet settles after a small overshoot.

## Liquid Glass

`BarSurface` and `BarGlassButton` set `backgroundMaterial="glass"`: `UIGlassEffect` on iOS 26 and
later. Each state tints the glass with a token: `glass.sheet`, `glass.control`, `glass.accent`. In
the browse state the glass has no tint.

All bottom-bar controls use interactive Liquid Glass (`glassInteractive`, requirement 41) so the
whole glass capsule or disc swells and lights under a press on iOS:

- The outer buttons (`bar-left` and `bar-right`) are `button` nodes directly styled with
  `BarGlassButton` (`backgroundMaterial="glass"`, `-exact-press-scale=1`) and `glassInteractive=true`,
  with no `overflow="clip"` and no `box-shadow` on iOS so UIKit's `UIGlassEffect` swells freely
  past its resting 48-point bounds without clipping. Setting `-exact-press-scale=1` claims authored
  press ownership so Exact's default opacity dim does not run (`opacity < 1` breaks
  `UIVisualEffectView` compositing).
- The middle pill (`bar-middle-surface`) sets `glassInteractive=(not open)` and its child buttons
  (`bar-middle`, `bar-menu`, `bar-reload`) set `-exact-press-scale=1` so the whole capsule morphs
  cleanly under any press while icons stay crisp. On iOS, `bar-middle-surface` omits the CSS
  `box-shadow` and `BarFill` while closed (relying on `UIGlassEffect`'s native elevation shadow and
  `-exact-glass-tint="glass.accent"` so no un-swelled inner pill or shadow rim ghosts inside the
  swelling glass), and holds `overflow="clip"` only while a sheet is open or closing (`sheetClip`,
  cleared 220 ms after close) or while `LoadBar` is active.

*Agent decision.* The Paper screens draw the browse bar as white at 18% with white text and icons.
On real glass the text and icons use the platform label colour (`-exact-label`). `[observed]` On the
simulator the glass stays light over a white page and over a dark page, so white content cannot be
read over a white page, and label-coloured content can be read over both.

*Agent decision.* On Web and Android, `BarFill` fades in over the tab grid's plus button at 0.8
while `overflow="clip"` clips it to the pill shape (requirement 22). On iOS, `UIGlassEffect`
tints the whole swelling glass via `glass.control` and `glass.accent` directly so no flat child
fill fights the interactive glass morph. `[observed]` Verified at 60 fps on iPhone 18 Pro Max
(iOS 27.2) across all browse (`bar-left`, `bar-menu`, `bar-middle`, `bar-reload`, `bar-right`) and
tab-grid (`bar-left`, `bar-middle`, `bar-right`) bottom-bar presses.

## Tabs button

The tabs button shows the two most recent tabs as two small cards (requirement 5). Each card has a
soft drop shadow and a hairline ring (requirement 21): the style `Thumbnail`, with the colours
`thumbnail.shadow` and `thumbnail.ring`. The card casts the shadow and a face inside it clips the
snapshot, because a box that clips also clips its own shadow.

`[observed]` Swapped icons share `SwapSlot` (`design.contract`, requirement 43), keeping both icons
mounted centered over each other and transitioning symmetrically over `250ms ease-in-out` between
`opacity=1, scale=1` and `opacity=0, scale=0.25` (with `transition="none"` and `scale=1` under
Reduce Motion). On Web and Android, `SwapSlot` also transitions `filter` between `"none"` and
`"blur(2px)"` on the GPU compositor. On iOS, `filter: blur(...)` (`BoxFilter`) was verified at 60
fps on iPhone 18 Pro to stall the main thread for 3–6 frames on first activation (`CIContext`
synchronous capture), lag ~175 ms behind on the shared serial `exact.box-filter` queue so icons
stayed blurred until snapping sharp on the final frame, and omit descendant `Thumbnail` outer
`box-shadow`s during the swap. On iOS, `SwapSlot`, `TrailingIn`/`TrailingOut`, and
`AddressIn`/`AddressOut` therefore omit `filter: blur(...)`, keeping every icon and address swap
100% Core Animation lowered at 60 fps with zero `BoxFilter` snapshots and intact thumbnail shadows.

*Agent decision.* The shadow values (black at 32%, 3 points of blur; a ring of black at 22%) are a
judgment. `[observed]` Both cards can be seen over a white page and over a dark page.

## Bar geometry

The grid uses the same outer footprint and button diameter as browsing; only the middle pill changes width. The grid has no top or bottom gradient.

In the browse state the outer right control is a plus for a new tab. The middle pill keeps the
address between a menu control on the left and a reload control on the right. In the tab grid the
middle plus and the outer check mark keep their existing jobs.

Values are from the Paper screens. `[observed]`

| Layout | Bar | Sheet |
| --- | --- | --- |
| Compact (width under 600: iPhone, folded Duo) | 12 from each side, 34 from the bottom, 48 high | Full width, attached to the bottom, radius 44 |
| Regular (unfolded Duo) | 381 wide, centred, 32 (portrait) or 24 (landscape) from the bottom | 401 wide, centred, attached to the bottom, radius 32 |
| Book fold (half-open Duo) | As regular, centred in the trailing half | As regular, in the trailing half |

*Agent decision.* A sheet reaches 44 points below the screen. Its four corners then share one
radius, and the bottom corners are never on screen.

*Agent decision.* At rest the search sheet shows `min(304 + keyboard, height - 118)` points and
the page menu shows `min(640, height - 74)`, and neither shows more than the full height (see
"Sheet height"). Both give the Paper heights on the iPhone frame
(640) and on the folded frame (560 and 604).

## Load bar

While the active tab refreshes or loads a page, `LoadBar` (`design.contract`) sits along the bottom
edge of the middle address pill across its entire width (`left=0`, `bottom=0`, `width=midW`,
`height=3`, requirement 37). The middle surface's `overflow="clip"` clips the bar to the pill's
capsule corners. It mounts only in the browse state (`not open and not inTabs`) while the active
tab is not idle, and carries `pointer-events="none"` so it never intercepts taps on the bar's
controls.

Each tab keeps its own `loadPhase` (`idle`, `start`, `start-finishing`, `loading`, `finishing`,
`fading`), `loadProgress`, `loadForced`, `loadNav`, and `loadStep` (`tabs.contract`):

- An explicit refresh (`reloadPage` from the bar or page menu, or `toggleDesktopSite`) enters
  `start` immediately with `loadForced=true` so feedback begins on press.
- `navigate` (`started`) binds `navigationId` or starts a new load; HTTP redirects with the same
  `navigationId` keep moving forward instead of resetting.
- One frame (`16 ms`) after `start`, `loadKick` enters `loading` (`0.22`) so `translate` glides
  smoothly from off the leading edge (`-100%`). `currententrychange` (`moved`) with `loading=true`
  advances to at least `0.68`, and `loadTrickle` gently approaches `0.90` on slow responses.
- `navigatesuccess` (`arrived`) enters `finishing` (`1.0`, `200 ms` ease-out), then `fading`
  (`opacity` to `0` over `180 ms`), then `idle`. A fast cached refresh that finishes during `start`
  passes through `start-finishing` so it still sweeps across from `0%` to `100%`; a same-document
  navigation (`loadForced=false`) that finishes in the same frame returns straight to `idle`.
- `navigateerror` (`loadFailed`) ignores stale `AbortError`s from superseded navigations and fades
  or clears active loads so the bar never sticks. If a reload is never confirmed by a `navigate`
  event (`loadNav == 0`, as on a cross-origin or CSP-blocked web iframe), `loadFallback` finishes
  it on web or fades it out on native so the bar never stays on screen.
- Switching tabs settles background tabs out of transient finish/fade phases. With Reduce Motion,
  `LoadBar` sets `transition="none"` in every state.

*Agent decision.* The bar is 3 points tall in `color.accent` (`neutral-900`) with a rounded leading
end (`radius.full`), and uses `translate` inside an `overflow="clip"` track so the fill glides
without deforming its leading cap or triggering layout.

## Sheets

The search sheet and the page menu are children of the middle surface. Their content rises and
fades in as the surface grows, and fades out as it shrinks.

The search sheet lists up to four recent entries (requirement 15). `recents` keeps what the person
entered: an address, or the words of a search. `icons` keeps each site's icon address from
`FrameNavigation.icons`; a site not seen yet answers its `/favicon.ico`.

*Agent decision.* A private tab adds nothing to `recents` or `icons`.

The field's keyboard is the web search keyboard (`inputmode="search"`), which has a space key and a
period key (requirement 17). `[observed]` On the simulator the URL keyboard (`inputmode="url"`) has
no space key, so a person could not type the words of a search.

The field's trailing control is the clear button while it holds text (requirement 18; the unbuilt
microphone control stays hidden until voice search is implemented), animating in and out with
`SwapSlot`. A press on the clear button empties the field and keeps the keyboard up. A sheet for
the current page opens with the page's address in the field, so it opens with the clear button.

### Sheet insets

A sheet's surface keeps its box, and its content stays clear of the side safe areas (requirement
19). `sheetInsetLeft` and `sheetInsetRight` are how far each side safe area reaches into the sheet's
box. They come from the sheet's geometry, so they are 0 where the sheet is clear of the safe area,
as the centred regular sheet is. The content column sits between the two insets and keeps its own
16-point padding. The address (see "Address flight") takes its place in an open sheet from the same
insets, so it stays centred in the page menu's top row and on the field's text in the search sheet.

`[observed]` The folded iPhone Duo simulator reports `safeAreaRight` 84: a status rail with the
clock is on the trailing side. Before this change the field's trailing control and the page menu's
Copy Link and Reload buttons were under the rail.

### Sheet focus

The search field takes focus 295 ms after the sheet starts to grow (the task `focusField`), right
after the 270 ms layout transition finishes and releases its display link (requirement 23). The
field has no `autofocus`. When the field already holds text (`draft != ""`), `focusAddress` calls
`selectText("address")` directly (which both focuses and selects); otherwise it calls
`focus("address")`.

`[observed]` When the press that opened the sheet also focused the field, the simulator drew no
frame of the growth until the keyboard was ready: for 5 frames at 30 frames a second, and for 13+
frames the first time the keyboard came up. With a `-exact-spring(400, 40, 1)` layout transition
and focus at 250 ms, the sheet was still ~28 points short of its resting height and `FieldText`
(220–400 ms) had just begun fading in when `focus("address")` ran. UIKit's `becomeFirstResponder()`
and `keyboardWillChangeFrame` stalled Exact's main-thread layout-transition display link for
~45–100 ms warm (3–5 dropped frames, freezing the rising sheet and text swap for ~8 consecutive
60 fps frames) and 334–682 ms cold (19–59 dropped frames). Switching `chromeSpring` to a finite
270 ms `cubic-bezier(0.32, 0.72, 0, 1)` curve, finishing `AddressAway` / `FieldText` /
`SheetContent` / `ScrimIn` by 240 ms, reserving `keyboard` in `SheetShell` from frame 0, and
running `focusField` at 295 ms eliminated the mid-transition frame drops (0 missed frames on the
app display link across cold new tab, warm new tab, warm URL edit, and page menu → search).

`[observed]` In the first frame after a press that opens either sheet, the pill's glass is not
drawn. The frame is there with one class and with one tint on the surface, so it is not a style
of this app. It is not fixed.

### Keyboard height

A sheet's height depends on the keyboard's height: the search sheet at rest is tall enough for the
field and the recent entries above the keyboard. The focus comes
after the sheet grows, so the sheet needs the height before the keyboard is up. `keyboards` keeps
the height last seen at each screen size, as "WxH height", and `keyboard` reads it. Before the
first time at a screen size the default is 320 points on wide compact screens (`w >= 430`, matching
iOS 27's `webSearch` keyboard on iPhone Pro Max) and 301 points on narrower screens (so the first
launch does not jump and trigger a second layout transition while the cold keyboard presents). While
the search sheet is at rest (`not sheetTall`), `SheetShell` and its scroller reserve `keyboard` from
frame 0 rather than waiting for `viewport.keyboardHeight`, so keyboard arrival triggers zero layout
mutations (`+0 −0 ~0`).

`[observed]` On the unfolded iPhone Duo, with 336 points for a keyboard that is lower, the sheet
grew to one place and then moved down when the keyboard came. `[observed]` On the folded Duo the
app kept "466x678 265" and read 265 at the next launch. The unfolded pose was not seen again with
the kept height: the simulator stopped showing its software keyboard.

### Sheet field

The top row of both sheets is one row, `SheetField` (requirement 24). In the page menu it holds
Back, Forward, the address, Copy Link and Reload. In the search sheet it is the field. A press on
the address in the page menu sets `sheet` to "search": the row stays, so its parts change place by
transition and nothing is cut.

- Back and Forward fade (`LeadingOut`) while their non-interactive glyph wrappers slide 24 points to
  the leading side (`LeadingGlyphOut`), so both opacity and translate lower to Core Animation.
- Copy Link and Reload scale and fade out (`TrailingOut` / `TrailingGlyphOut`), and the field's
  trailing control scales and fades in (`TrailingIn` / `SwapSlot`), all lowered to Core Animation
  with no `BoxFilter` blurs on iOS.
- The row's focus ring fades in via a `border-box` pill border overlay (`FieldRingIn`/`FieldRingOut`)
  rather than transitioning an inset `box-shadow`, avoiding `InsetShadowCaster` offscreen masks and
  60 Hz path rebuilds.
- The address flies to the field's text (see "Address flight").
- The menu's tiles and rows leave, and the recent entries rise in below the row.

`SheetShell` holds the row and what is below it, and fades both out when the sheet closes.

### Sheet height

A sheet is a panel as tall as the screen allows: its top is 8 points below the status bar. It is
attached to the bottom of the screen in every layout (requirement 30). At rest only its top part is
on the screen: the page menu's content, or the search field and the recent entries above the
keyboard. `sheetTall` says that all of it is on the screen. On a short screen the resting height is
already the full height.

What the sheet holds ends at the bottom of the screen, or at the keyboard's top, so a recent entry
is never under the keyboard. It scrolls where the sheet shows all of itself and cannot grow.

*Agent decision.* The first design drew the regular search sheet 320 points high above the
keyboard. It is now the compact sheet at a width of 401 points.

### Sheet pull

A finger that pulls an open sheet moves the middle surface with it (requirements 25 and 30): `pull`
is the distance. The sheet goes down without a limit and up as far as its full height. When the
finger lifts, `pull` returns to 0 and the sheet moves to its place from where the finger left it:

- 64 points up (or half of the way it can grow, if that is less), or a flick up: the sheet becomes
  tall. A flick up wins over a distance pulled down.
- 96 points down, or a flick down: a tall sheet returns to its resting height, and a resting sheet
  closes.

One finger moves one thing: the sheet or its list, never both. A pull on the top row moves the
sheet, except on the text field. Where the list scrolls, a pull up on it scrolls it. A pull down
on it moves the sheet while the list is at its top (`listTop`), and scrolls the list otherwise.
The list's `touch-action` is `pan-down` at its top and `pan-y` below it. The scroller reads it
when a drag starts, so a drag down at the top is not the list's, and the surface's `pan` takes
it. A drag that scrolls the list back to its top stays the list's until the finger lifts.

The surface sits in `SheetPull`, a layer that takes `pull` as a `translate`. The surface keeps its
own spring for its size and place. While the finger is down the layer has no transition. When the
finger lifts, the layer returns on the same branch of `chromeSpring` as the surface.
The layer returns up while the surface moves down,
on one spring, so the sheet moves on from the finger with no jump and no dip.

A change of the screen's size (a fold, an unfold, a turn) closes an open sheet (requirement 31):
the root's `resize` runs `screenResized`. The sheet's size and place belong to the old screen.

The surface has `touch-action="none"`, so the browser leaves it the drag on the web host.

`[observed]` On the simulator a pull of 50 points returned and a pull of 160 points closed the
sheet. `[observed]` A pull that starts on the text field does not move the sheet: the field keeps
its own drags. A flick (`swipe` with `swipe-direction="down"`) on the field did not close the
sheet either, so there is none.

`[observed]` Exact's own drag for a sheet's height (`heightDragFor`) was tried first. On iOS it
does not start on a button, and the sheets are made of buttons, so the sheet could be dragged only
from the gaps between them. A `pan` hears a drag that starts on a button.

`[observed]` On iOS (Exact c8a8c75), a node whose own `transition="none"` is removed keeps no
transition: its style's transition does not come back. The first version turned the surface's
transition off with `transition=(pull != 0 ? "none" : none)`, so on release the sheet jumped back
to its place in one frame, and a closing sheet first jumped to its open place. `SheetPull` writes
the transition on the layer in every state, so it never relies on the style's.

`[observed]` The first version let the list take a pull down at its top and stepped the sheet down
once the list was 64 points past its top. The list snapped back and the sheet jumped under the same
finger. That rule is gone.

*Agent decision.* The 64 and 96 points and the 600 points a second are a judgment.

### Scrim

A layer between the page and an open sheet darkens the page (`scrim.tint`, black at 32%). It fades
with the sheet. A press on it closes the sheet.

The first version also blurred the page (`backgroundMaterial="ultra-thin-dark"`). The blur was too
strong, so the layer is a dark overlay only. `[confirmed]` Nathan Schroeder, 2026-11-25.

*Agent decision.* The 32% value is a judgment.

## Address flight

The address is one `text` in the middle surface through every state, in a holder. The holder's
parent row changes place with the state: centred in the pill, centred in the page menu's top row,
and at the field's text when editing the current address in the search sheet. The row follows the
bar's layout transition as its inset changes, and the holder moves within it. Otherwise the address
jumps down and right on the first frame while the pill is still collapsed. On the way to editing
the current address (`not composing`), the holder fades from 80 to 170 ms (`AddressAway`), and the
field's own text, which is the full address, fades in from 120 to 230 ms (`FieldText`): the address
is seen to arrive and crossfade smoothly before `focusField` runs at 295 ms. When opening a blank
new tab (`composing`), the current page's address stays at the pill's slot and fades out over 90 ms
(`AddressDismiss`) while the blank field's placeholder enters with the sheet (`FieldTextBlank`,
30–180 ms), instead of flying the current tab's URL into the new tab's blank field. The lock icon
unmounts directly without a fading ghost so the moving address never crosses over it. For the tab
grid the text itself blurs out as the plus blurs in.

`[observed]` A `filter` animates as a transition and not in `keyframes`. So content that swaps stays
mounted and trades places by transition (`SwapSlot`, `AddressIn` and `AddressOut`).

## Vertical bar

On the iPhone Duo UIKit puts the status bar in a vertical bar at one side of the screen, and the
safe area keeps that side clear: the simulator reported `safeAreaRight` 84 and `safeAreaTop` 0. A
page then lost that width. The app turns the vertical bar off (requirement 28): the status bar is
at the top again, and a page is the full width.

UIKit asks a view controller for `preferredVerticalBarBehavior` (iOS 27.1), and
`UIVerticalBarBehavior.disabled` turns the bar off. It asks the window's root view controller, or
the controller of the nearest presentation. Exact owns the root controller and has no setting for
this, and UIKit owns an alert's controller. So `modules/apple/WindowHatch.swift` replaces
`UIViewController`'s own answer, once, when the window connects: every controller in the app
answers `disabled`.

`[observed]` With the answer on the root controller's class only, the vertical bar came back while
the Close All alert showed, and went away again after it. With the answer on `UIViewController`
the status bar stays at the top through the alert.

*Agent decision.* UIKit's header says to turn the vertical bar off for a layout that horizontal bars
serve better, and to keep the choice stable. The app turns it off for the whole app, by the request
(requirement 28).

`[observed]` With the bar off the folded Duo simulator reports `safeAreaTop` 82 and no side safe
area. The sheet insets (see "Sheet insets") are then 0 there; they still apply wherever a side safe
area reaches into a sheet.

## Pages

Each tab is one `iframe` in the `persist:browser` partition. A tab's `src` never changes after the
tab is made, so the frame keeps its page; `navigate` moves it.

`[observed]` Hiding the front page's frame (`display="none"`) while the grid shows delayed the
return to the page by more than three seconds on the simulator. The front tab's frame stays shown
under the grid. Frames of the other tabs are hidden.

### Load errors

When a navigation fails with a non-aborted, non-recovering error (`NetworkError` or `crashed`),
the tab records the failed destination and shows a centered error surface over the frame with a
"Try Again" button (retrying the failed destination directly) and, when a previously committed page
remains loaded underneath, a "Go Back" button. Aborted navigations (`AbortError`, including
superseded navigations, downloads, and external scheme handoffs) and recovering crashes do not
trigger the error surface.

### Page zoom

Page Zoom scales the rendered frame, not the browser controls or the page's layout. Its top-left
corner stays at the page's top-left corner, so headings and paragraphs keep their layout while
their pixels grow or shrink. The page menu offers 50–200% in 25-point steps. Regular tabs remember
zoom by HTTP(S) host (including any explicit port), across paths, tabs, and launches. Private tabs
share a separate in-memory preference until the last private tab closes. Site Settings can remove
the preference, returning that site to 100%.

### Find on Page

On iOS, Find on Page closes the page menu and opens the current web view’s system find navigator.
WebKit handles the query, match highlighting and stepping between matches. The app keeps only the
target tab ID and a request counter, neither persisted. A newly mounted frame takes its current
counter as a baseline; switching tabs or changing the page insets does not reopen Find. The web
menu omits Find because the app cannot search arbitrary cross-origin frames there.

### Request Desktop Site

On iOS each tab starts in mobile mode. The page menu requests the opposite mode and closes. The
page hatch sets WebKit's preferred content mode before reloading the current history entry in the
same web view. Links opened in that tab keep its mode. Other tabs, including private tabs, keep
their own. The web build omits the control because it cannot choose an iframe's user agent.

### Page insets

Exact pins a frame's content insets to zero. `modules/apple/PageHatch.swift` gives a page a
browser's insets instead:

- The scroll view follows the safe area, so a page starts below the status bar and scrolls under
  it. `[observed]` A page that declares `viewport-fit=cover` still reaches under the status bar.
- `WKWebView.obscuredContentInsets` (iOS 26) names the status bar and the browser's bar as covered.
  WebKit ends the page's layout viewport at those lines, so a fixed banner or a sticky header
  shows clear of them, and the page still scrolls under both.
- The scroll view's bottom inset lets the last line of a page scroll above the bar.

The Contract gives the hatch the numbers as data words on the frame: `data-top` and `data-home`
are the safe area, and `data-bar` is the bar's top plus 8 points, from the bottom of the screen.
`[observed]` On the simulator, expo.dev's fixed cookie banner sits above the bar and the page's
content passes under the bar.

*Agent decision.* Before iOS 26 only the scroll insets apply, so fixed content stays under the bar.

A page shows under the bar on every page (requirement 27). `[observed]` When a page has a fixed
bar along its whole bottom edge, WebKit paints that bar's colour over the covered strip below it:
a `WKColorExtensionView` in the scroll view, as tall as the bottom inset. The page then did not
show under the browser's bar. A fixed toast that does not reach both sides did not cause it.
`[observed]` WebKit's symbols have no public switch for the strip; the only setter is the private
`_setShouldSuppressTopColorExtensionView:`.

*Agent decision.* The hatch gives the strip's view an empty mask when WebKit adds it. It finds the
view by its class name and by its place in the lower half of the web view, and calls no private
method. `[observed]` On the simulator the strip was gone on a first load, after a navigation and
in a new tab (a page with a fixed bar along its bottom edge). The view at the top edge is left, so a
fixed header's colour still fills the status bar. If
WebKit renames the class, the strip shows again and nothing else changes. The other choices were to
keep the strip, as Safari does, or to remove the bottom inset, which puts a page's fixed bottom
content under the bar again.

## Tab flights

A full-resolution tab card (`TabFlightCover`: laid out at screen width `w x (flyHeaderH + flyPreviewH)`
with `flyK = w / cardW`, rounded continuous frame, `scaleK`-scaled three-layer selected border-shadow
`cardSelectedFlightShadow(scaleK)` matching `shadow.card-selected` on every column count,
44-point-equivalent warm header with favicon, title and close glyph, and the full-screen page
snapshot) flies between the screen (`scale=1`) and its grid slot (`scale=cardW / w`) under the bar,
so the bar stays over it at every moment (requirement 26). On iOS, `FlightCardChrome`
(`flight-frame`/`flight-surface` for tap flights and `pinch-frame`/`pinch-surface` for pinch)
keeps the underlying Contract frame at static `border-radius=0` / `box-shadow="none"` so Exact never
overwrites corner clipping mid-flight, and drives scale-compensated screen-space continuous corner
radius (`0 <-> 22 pt` visually, `22 * p / currentScale` locally, clipping content overflow on every
frame without mid-flight overshoot) plus the exact screen-space three-layer `shadow.card-selected`
box-shadow (`2 pt` ring and `0 2 4 -1` / `0 4 10 0` elevation scaled by `1 / currentScale`, fading
smoothly to `0` at full screen so no border-shadow arcs or thick strokes appear in the corners on
iPhone Duo or iPhone): locked to Core Animation's live presentation transform on `360 ms
smooth-ease-out` zoom-out (`down`), `400 ms smooth-ease-out` zoom-in (`up`), 1:1 finger scale during
pinch tracking, and critically-damped spring (`stiffness=420, damping=41`) on pinch settle/cancel.
Scaling DOWN from full screen keeps
`<image>` decoded at full 3x Retina sharpness with zero blur and zero 2-pixel shift when covering
or uncovering the live `WKWebView`, and keeps header typography, icons, and corners razor-sharp
throughout the flight. The cover is placed in the root after the grid and top switcher (`z-index=2`)
and before the bar's surfaces, transformed around its center (`transform-origin="50% 50%"`, so iOS
lowers `translate` and `scale` straight to Core Animation). `flyTransition` moves scale and
translation together on `smooth-ease-out` (`cubic-bezier(0.22, 1, 0.36, 1)`): `360 ms` zooming out
to the card (`down`) and `400 ms` expanding into the page (`up`). `flyHeaderTransition` fades the
card header smoothly in (`0 -> 1` over `220 ms smooth-ease-out` after a `100 ms` delay) once the
card clears the status bar and Dynamic Island on zoom-out, and fades it cleanly out (`1 -> 0` over
`130 ms ease-out`) before hitting the status bar on zoom-in, so the title never pops in or crashes
through the status bar. The bottom bar morph (`inTabsBar`) starts on the exact frame `shrink`
launches `down`, so the bar and card move in lockstep. While `flight == "up"`, the grid stays
mounted with a CA-lowered opacity fade (`GridExiting`, `220 ms` delay + `140 ms` `ease-out`) and
unmounts cleanly once the flight lands, avoiding main-thread-sampled exit frames and mid-flight card
teardown. Reduce Motion fades the grid instead and does not wait for capture.

The underlying `TabCard` stays mounted at `opacity=0` during both tap zoom-out (`drop`/`down`) and
pinch-to-tabs (`pinching`), keeping its preview raster and `Favicon` decoded and warm before
handoff. While browsing and across grid mount (`not inTabs or pinching or flight == "drop" or
flight == "down"`), a non-interactive `opacity=0` cache-keeper behind the active page holds live
card-sized (`cardW x previewH`) `<image>` views and `18x18` favicons for the first viewport of tabs
(`columns * 2`), preventing Exact's `SessionRest.trimCold` from evicting mutable `app:/cache/`
decodes so `RasterLoader.mountPass` paints every visible tab preview and warmed `Favicon` on frame 0
with zero blank-white or fallback-letter flashes. `TabCard`, `TabFlightCard`, `TabFlightCover`,
and `TabFace` pin `font-optical-sizing="none"` (locking `InterVariable`'s `opsz` axis to its
14-point Text metrics even at `14 * scaleK`) with matching scaled `line-height` and flex proportions
so title width, baseline, and truncation never shift at handoff. `flyX`,
`flyY` and `flyScale` return to their resting defaults when a flight ends. A press on the pill or
one of its controls does nothing while the tabs button waits for the snapshot: `[observed]` on the
web host that press opened a sheet over the grid that was about to show, and an address entered
there left the grid over the page.

- On iOS, pinching inward at minimum zoom lifts a 1:1 Retina snapshot of the page inside the
  full-resolution `TabFlightCard` (`width=w`, `scale=1 -> cardW / w`) over the actual grid
  (`pinch-stage` at `z-index=2`, above the top switcher and below the bottom bar). Its scale,
  position and rotation follow the two fingers; spreading them again reverses the pinch without
  committing. Only the final scale counts: at 75% or smaller it settles upright into the top-left
  preview. From the first visible frame of the pinch, the underlying `TabCard` in slot 0 stays
  mounted at `opacity=0` with `hatch="pinch-target"` so its fresh screenshot and favicon finish
  decoding during the gesture. While idle, `TabFlightCard` sits offscreen at `left = w + 32` with
  `hatch="pinch-header"` at `alpha=1` so Exact pre-rasterizes its title text at full Retina
  resolution before the pinch starts; at `.began`, its page fills the screen (`scale=1`) and
  `pinch-header` starts at `alpha=0` and smoothly ramps `0 -> 1` between scales `0.86` and `0.55`
  once the card clears the status bar and Dynamic Island (reversing 1:1 if the fingers spread back
  out). A non-bouncing spring (`mass=1, stiffness=420, damping=41`) brings the card upright into
  the slot while `header.alpha` settles smoothly to `1` (or `0` on abort), and the hatch holds
  `TabFlightCard` over slot 0 until `TabCard` reports its decoded shot ready
  (capped at 180 ms) and hands off in the exact UIKit commit that flips `TabCard` to `opacity=1`,
  eliminating white flashes on landing. The other cards already occupy their eventual slots.
  Releasing above that threshold or interrupting the pinch returns to the page without changing the
  grid order. With Reduce Motion, the snapshot fades and the cards do not slide.
- To the grid: the tabs button asks for a snapshot of the page (`captureScreenshot`). A pinch
  that starts on an enlarged page zooms it out instead. On the web, the tabs button remains the
  way to open the grid; the browser shell cannot observe touches inside a cross-origin page. The
  full-resolution card cover is placed at `scale=1` over its page ("cover", `opacity=0` while its
  full-resolution snapshot decodes over the live page without flashing) and flips to `opacity=1`
  as the grid shows when its picture is drawn, or after 160 ms ("drop"). One frame later the card's
  place is read with `frame()`, and the card scales down to its slot ("down", 360 ms) in lockstep
  with the bar while its header fades in below the status bar.
- From the grid: the card's place is read at the press and the full-resolution card cover is placed
  on it ("lift", `opacity=0`) while the real `TabCard` stays visible underneath until the cover's
  snapshot and favicon decode. One frame later the page takes the grid's place under it, the real
  `TabCard` hides, and the cover expands to full screen ("up", 400 ms) while its header fades out.
  The grid stays behind the flight and then fades.

380 ms after a zoom-out (`down`) or 420 ms after a zoom-in (`up`) starts, the cover is removed and
the warm `TabCard` or live page underneath takes over atomically.

`[observed]` The first version used a shared element (`sharedElement`): the page and its card had
one name, and the host flew the new holder from the old one's place. The iOS host lifts a flying
element into a layer above every sibling of the app's root
(`host/apple/Sources/ExactFlights/IOS/FlightsIOS.swift`, `setPaintForeground()`), and no `z-index`
goes above that layer. So the flying page covered the bar until it landed.

`[observed]` Without the wait for the picture, the grid showed for one frame before the new
snapshot was drawn over it.

*Agent decision.* On iOS, `FlightCardChrome` animates scale-compensated screen-space `cornerRadius`
from `0` (full screen) to `22 pt` (card slot, `22 * p / currentScale` locally) with continuous
corner clipping and syncs the scale-compensated three-layer `shadow.card-selected` shadow paths on
every frame (locked to Core Animation's live presentation transform on `smooth-ease-out` tap
flights, 1:1 finger tracking plus critically-damped spring on pinch) so full-screen frames show zero
corner cutouts, mid-flight corners never overshoot `22 pt`, the border ring stays a uniform `2 pt`
on iPhone Duo and iPhone, and landing matches `TabCard`'s `shadow.card-selected` pixel-identically.
Android's `PinchHatch` interpolates its rounded-rect outline monotonically from `0` to `22 dp`
screen-space across pinch progress.

## Close all

A press on the close-all button opens `CloseAllAlert` (`close-all.contract`) over the grid and the
bar (requirements 32 to 35). The alert holds an icon, a title, a message, a stack of cards in a
frosted bin, the Close button, Cancel, and a note that names the tabs of the other kind, which
stay.

The cards are copies (`TabFace`) of every card currently in view on screen. `pressLeft` reads each
card's place with `frame()`, keeps every card intersecting the viewport (no fixed 5-card cap), and
hides the real ones while their copies are out. A copy moves by a transform, as a tab flight does
(see "Tab flights"), so it can pass between the bin's opening and the bin's body.

`closing` is the alert's phase:

| Phase | What happens |
| --- | --- |
| `lift` | The alert is drawn in its first state and the copies are on their cards. 16 ms later: `in`. |
| `in` | The grid blurs behind a fading `veil.wash` (`color.surface`, `#f5f5f5`, matching the tabs screen ground). On iOS, `CloseAllBlurHatch` animates a native `UIVisualEffectView.effect` via `UIViewPropertyAnimator` (`280 ms smooth-ease-out` in / `180 ms ease-out` out) on the GPU compositor with zero CPU snapshots; Web and Android fade `backdrop-filter`. The words enter gently from `0.98` scale (`350 ms smooth-ease-out`). Each copy flies behind the header and action buttons into the stack (`280 ms smooth-ease-out`), turns, scales down in `200 ms`, and rises `round(binH * 0.14)` (~27 pt on iPhone) over the bin. 105 ms later: `rest`. |
| `rest` | The copies drop into the bin on a restrained spring (`-exact-spring(280, 24, 1)`, damping ratio `0.72` / bounce `~0.28`, `~4%` gentle cushion) matching both "4 principles of transition" and `easing.dev/elegant`. What is outside the bin below its rim is cut off from now on. 260 ms later: `ready`. |
| `ready` | The copies are at rest. Their blur shows, and the bin's thick frost fades away over it. |
| `drop` | Close: the copies fall through the bin's bottom, out of sight. 130 ms later: `hold`. |
| `hold` | The bin is empty. 150 ms later: `out`. |
| `out` | Closed tabs move to `retiredTabs` behind the still-opaque veil (keeping WebViews mounted so frames stay smooth), the switcher unblurs directly to `0`, and `"No tabs"` fades and rises in smoothly (`emptyEnter`). The alert words ease to `0.98` scale and fade (`180 ms ease-out`), the bin fades, and 200 ms later the alert unmounts. |
| `back` | Cancel: the alert leaves the same way, and each copy rises out of the bin and flies back to its card. 400 ms later the real cards show again. |

The alert keeps the counts and the current tab it opened with, so nothing in it changes while it
leaves.

`[observed]` The timing comes from the reference recording (60 frames a second), frame by frame
from the press:

- Frame 1: the cards have left their places and the page behind has started to blur. The words
  are larger than at rest, blurred, and about half opaque.
- Frames 1 to 7: each card moves to the stack, shrinks and rises about 80 points over the bin.
  Frames 7 to 18: it sinks into the bin, and by frame 24 it is at rest.
- Frames 4 to 7: the bin fades in and rises a few points.
- Frames 1 to 8: the words settle from about 1.08 times their size. The title moves down and the
  button up, toward the middle of the screen.
- After the press on the confirm button: the cards fall behind the bin's rim in 5 frames, the empty
  bin holds for about 10 frames, and the alert leaves in about 8 frames, growing and blurring as
  the screen behind it sharpens.

`[observed]` On the iPhone 17 Pro Max simulator (iOS 27.2), recorded at 60 frames a second, the
app's alert moves on every frame. The cards reach the stack in about 6 frames and are at rest in
about 15. On Close they are behind the rim in about 5 frames, the empty bin holds for about 11, and
the alert leaves in about 9.

Each of these was tried on the simulator and held the first frames of a step, so it is not in the
alert:

- `[observed]` A blur of the grid and a blur of the words (`filter`). The iOS host draws a filter
  as a picture of its box. The grid's picture held the flight for about 100 ms.
- `[observed]` A keyframe animation for the rise and the sink (`bin-arc`). It held its first frame
  for about 150 ms. The rise and the sink are two transitions, `in` and `rest`.
- `[observed]` A blurred shadow on the flying cards. Each card keeps its face's small shadow.
- `[observed]` A fade of the falling cards. They fall instead, and the bin and the cut hide them.
- `[observed]` Closing the tabs at the press. Removing their pages stopped the frames for longer
  than the empty bin's hold. The tabs close when the alert has gone.
- `[observed]` On iOS a glass or blur view is not drawn while an ancestor's opacity or scale
  changes. A `backgroundMaterial` wash and a glass bin disappeared at once instead of fading.
  So the wash is an opaque white fill (`veil.wash = paper-white`, requirement 38), the bin is a frosted fill, and no ancestor of the Close button's
  glass fades or scales. The glass does not scale with the words.
- `[observed]` A red fill inside a `glassInteractive` box, clipped to the box. Under a finger the
  fill and the label swelled, and the button's outline did not. The Close button is the
  platform's `prominent-glass` button, tinted with `color.danger`, and the whole of it swells.
  It shows only while the alert is at rest (`ready`, `drop`, `hold`). As the alert comes in and
  leaves, a plain red button of the same shape and label takes its place and fades. Only one of
  the two shows at a time: the glass tint over the plain red drew it darker (`#c20006` for
  `#e6000b`).
- `[observed]` The iOS host draws `backdrop-filter` as the system's light blur, whatever radius is
  asked, and a blur is not drawn while its box fades. So the blur of the cards in the bin is a box
  of its own that shows from `ready` to `hold`. It shows at once under the bin's thick frost, and
  the frost then fades away over 320 ms. When the blur showed with a thin frost and no fade, it
  came in within one frame. The frost comes back at once when the blur goes.
- `[observed]` A card is taller than the bin and shrank as it flew. With a rise of 72 points and the
  cut from `ready`, a card from the grid's lower row hung below the bin's bottom for about 10
  frames as it came in. The cards now rise 120 points and shrink in 240 ms, and the cut starts at
  `rest`, when each card is near the stack and inside the bin's walls.
- `[observed]` The floor shadow showed through the bin's base as the bin faded. Each shadow is cut
  away where the base covers it (`clip-path`).

The current bin uses the Apple wastebasket emoji with its original alpha channel (`assets/wastebasket.png`). Its square aspect ratio stays fixed on Duo. `cardCut` traces the asset's measured wire-wall and bottom-ring centerlines proportionally (`0.082..0.918` at the top lip `0.068 * binH`, tapering to `0.174..0.826` at the bottom ring `0.944 * binH`) via a single static GPU `CAShapeLayer` `clip-path`, and the card fan is centered symmetrically (`fanX` `-14..+14`, `fanTurn` `-6deg..+6deg`), keeping every tab card clipped pixel-cleanly inside the wire mesh at rest and during the drop. The modal stays above the chrome (`z-index=3`) through every phase, including Cancel, so the blur and veil fade smoothly over the top switcher and bottom bar on exit without popping.

*Agent decision.* `color.danger` is Tailwind's red-600 in Display P3,
`oklch(57.7% 0.245 27.3)`, which iOS draws as `#e6000b` in a screenshot. The recording's button is
`#e9002d`; the earlier `#dc2626` was duller. White on it measures 4.9:1 (WCAG 2), more than the
4.5:1 that text needs.

*Agent decision.* The words are the app's: "Close All Tabs", "Close 3 Tabs", and a note that the
tabs of the other kind stay open. The note shows only when there are such tabs.

*Agent decision.* The alert is a `box` with `role="alertdialog"` and `aria-modal`, and not a
`dialog`: a native alert has no room for the cards. The grid and the bar are `inert` while it
shows, so a screen reader reaches only the alert. On the web, Escape does not close it.

## Tab pager

Private tabs and regular tabs are two pages of one horizontal `scroll` with mandatory snap
(requirement 13). The private page is on the left, as its segment is in the control. A swipe pages
between them. A press on a segment calls `scrollIntoView` with `behavior="smooth"`, so a press and
a swipe are the same motion. The thumb (`SegmentThumb`) is driven directly by `#pager`'s
`scroll-timeline="--pager x"` (`animation-timeline="--pager"`, `pager-thumb` keyframes), stretching
gently across the midpoint and sliding in the scroll's own frame with zero per-scroll state updates
or layout-spring restarts; `paged` only updates boolean `privatePage`. Done opens the current or
most recent tab on the visible page; if that page is empty it opens the new-tab address field.

*Agent decision.* The second request asks for the pager, so private tabs now exist. A private
tab's frame uses the partition `private`, which has no `persist:` prefix. The plus button makes a
tab of the kind the pager shows, and the close-all button closes the tabs of that kind. The private
page has no design, so it looks like the regular page and shows "No private tabs" when empty.

## Tab grid

*Agent decision.* A card's preview has the screen's aspect ratio (requirement 8), so a snapshot
lands in it with no crop. The Paper screens draw cards 268 points high (216 on the folded Duo);
with the screen's ratio a card on the iPhone frame is 472 points high.

Each tab card (`TabCard`, `TabFace`, `TabFlightCard`) replaces the old single flat shadow with the
three-layer subtle border-shadow (`shadow.card`, requirement 42): in light mode
`0px 0px 0px 1px rgb(0 0 0 / 0.06), 0px 1px 2px -1px rgb(0 0 0 / 0.06), 0px 2px 4px 0px rgb(0 0 0 / 0.04)`,
darkening on `:hover` (`shadow.card-hover`) to `0.08 / 0.08 / 0.06`; in dark mode
`0px 0px 0px 1px rgb(255 255 255 / 0.08)`, brightening on `:hover` to `0.12` (the second and third
layers resolve to zero alpha in dark mode so native hosts omit them). The selected card uses the
same flush box-shadow border method with no gap (`shadow.card-selected`: `0px 0px 0px 2px`
`light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85))` plus soft elevation layers
`0px 2px 4px -1px rgb(0 0 0 / 0.10), 0px 4px 10px 0px rgb(0 0 0 / 0.08)` in light mode), cast on
the outer `TabCardFrame` so hover never hides selection and selection changes never remount the
card.

The grid has 2 columns in a compact layout, 3 in regular portrait and 4 in regular landscape.
`[observed]` Paper screens. Across a book fold the grid is two columns on each side of the hinge.

Regular and private tabs each have their own most-recent-first order. The active tab takes the
first slot when the overview opens. If it already occupies that slot, no other card moves.
Closing one tab removes it from `tabs` immediately, exits its card smoothly (`cardCloseExit`:
`160 ms ease-out` fade + `0.94` scale on iOS/Web), and moves the surviving cards into the gap
together on the same non-bouncing layout spring, including across row boundaries, while holding the
closed tab's hidden `WKWebView` in `retiredTabs` until no sheet, flight, alert, or grid spring is
running (staggered teardown via `reapRetired` at 900 ms) so synchronous web view destruction never
stalls the reflow or Close All exit. The empty state (`"No tabs"` / `"No private tabs"`) is
absolutely positioned at `top + 96` so it never shifts an exiting card, and enters with a soft fade
and 6-point rise (`emptyEnter`: `260 ms smooth-ease-out`, `60 ms` delay) instead of popping in. There is no stagger on the cards. With Reduce Motion they take
their new places immediately, and the pinched page cross-fades over the real grid. Only the
offscreen `TabFlightCard` in `pinch-stage` registers `hatch="pinch-face"`; regular grid cards do
not. `PageHatch.swift` caches per-web-view inset/mode/find state so unrelated `data-overview`
updates are no-ops, and coalesces `keepPageUnderBar` sublayer observations via
`NSClassFromString("WKColorExtensionView")`.

The control above the grid is 4 points below the top inset, and the grid starts 28 points below the
control. The top inset is the top safe area, and at least 16 points (requirement 20). Under Exact's
content-owner safe-area model (LLP 1123 D14), `#pager`, each `TabPage` scroller, and `sheet-scroll`
declare `-exact-safe-area-ignore="container"` because the app lays out its full-bleed scrollers and
bottom clearances explicitly from `exactViewport()` insets (preventing double top/bottom insetting
and unintended vertical overflow on `#pager`). Horizontal grid padding clears side safe areas with
`max(16, safeAreaLeft/Right)`.
`[observed]` With its vertical bar on, the iPhone Duo simulator reported `safeAreaTop` 0 folded and
unfolded, and the control was 4 points from the top edge there. The vertical bar is off now (see
"Vertical bar"), and the minimum stays for any device with no top safe area.

*Agent decision.* The 16-point value is a judgment. It is the design system's `space-4`.

## Android

Android builds share the same Contract views, Forma tokens, and motion curves as iOS while adapting
to Android's window insets, WebView lifecycle, system Back navigation, and painted surface host.

- **Frosted surfaces and colour gamut:** Exact's painted host rejects out-of-sRGB `color(display-p3 ...)`
  values, so `red-600` is declared as sRGB `#e7000b` (4.77:1 with white on the Close All button).
  Because Android renders `backgroundMaterial="glass"` through `host/painted` rather than Apple's
  `UIGlassEffect`, Android uses translucent frosted tokens (`glass.bar-android` and
  `glass.sheet-android`) with subtle hairline borders and drop shadows so the bar and sheets remain
  legible over both light and dark pages.
- **System bars and safe areas:** The design system is light-only (`scheme=fixed`), so Android sets
  `status-bar-style="dark-content"` and `navigation-bar-style="dark-content"` to keep status and
  3-button navigation icons legible even when Android System Dark Mode is active. The bottom bar
  clears gesture and 3-button navigation bars with `barBottom = max(viewport.safeAreaBottom + 8, 24)`.
  Android WebViews sit below the status bar (`pageTop = viewport.safeAreaTop`, `pageH = h - pageTop`),
  and tab flight and pinch transforms align to `(pageTop, pageH)` so cards land without vertical offset.
- **Tab preservation and accessibility isolation:** On Android, `display="none"` destroys hosted
  WebViews and `View.INVISIBLE` / `onPause()` blanks Exact `Natives` `RenderNode` snapshots. All
  mounted tabs therefore stay `display="flex"` while inactive tabs shift offscreen
  (`left = 0 - w - 200`) behind an opaque `color.background` shield. `PageRegistry.bind` stamps
  `web.tag = frameId` and falls back to URL and active-translation matching so tabs never swap across
  Android configuration changes (rotation, Dark Mode, nav-mode switches). When covered by a sheet,
  the Tab Grid, or Close All Alert (`pageCovered`), `app.contract` sets `inert`, `aria-hidden`, and
  `data-covered="true"`, and `PageRegistry.kt` sets `IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS`,
  disables focusability, and clears stray WebView focus so TalkBack and keyboard focus stay trapped
  in the active surface.
- **WebView capability fallback:** `partition` is gated on `page.iframePartition`. Devices with
  WebView multi-profile and `NAVIGATION_LISTENER` support use `persist:browser` and `persist:private`
  (clearing `persist:private` via `@exact/browser` `clearSiteData` when the last private tab closes).
  Older WebViews (such as API 36 emulator WebView 133) omit `partition` and sync URL, title, history
  flags, and load completion through `load=pageLoaded(t.id)` -> `PageRegistry.pageLoaded`.
- **Android hatches and modules (`modules/android/`):**
  - *Find on Page:* `sheets.contract` renders a floating glass `FindBar` (always mounted with
    `FindBarIn`/`FindBarOut` opacity and translate transitions so exit animations play without
    `-exact-exit-animation`), wired through `Module.kt` to `WebView.findAllAsync`, `findNext`, and
    `clearMatches`.
  - *Request Desktop Site:* `PageRegistry.kt` rewrites the WebView User-Agent to an `X11; Linux x86_64`
    desktop string (stripping `Mobile` and `; wv`), enables `useWideViewPort` and `loadWithOverviewMode`,
    and reloads the current page.
  - *Tab screenshots:* `PageRegistry.captureTab` renders the WebView into a scaled `Bitmap`, writes the
    PNG off the UI thread into `app:/cache`, and invalidates the WebView. Under `exact test`
    (`context.agent == true`), it returns `{ ok: false }` so the grid transition stays synchronous.
  - *Pinch to tabs:* `PinchHatch.kt` attaches an `OnTouchListener` on the active WebView to drive the
    two-finger inward pinch directly into the Tab Grid (`pinch-stage` / `pinch-face` / `pinch-target`).
- **System Back:** `main` binds `navigationBack="android-back"` to a hidden action button mounted
  whenever `canHandleBack` is true. `handleAndroidBack` unwinds Close All -> FindBar -> Summary ->
  Site Settings -> open sheet -> Tab Grid -> WebView history, yielding back to Android when nothing
  remains to pop.
- **Sheet scrolling vs. pull-to-dismiss:** When an Android sheet is expanded or non-expandable,
  `bar-middle-surface` sets `touch-action="pan-y"` so `sheet-scroll` scrolls natively without `pan`
  stealing drags, while the top `SheetField` wrapper keeps `pan=pullSheet` + `touch-action="none"`
  for pull-to-collapse and pull-to-dismiss.

## Not done

`TODO.md` lists the controls that do nothing yet and the behavior that is missing.
