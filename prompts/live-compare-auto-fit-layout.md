# Task: Auto-fit Live Compare panes in both dimensions (kill outer overflow)

## Context
- Live Compare (`app/live-compare/live-compare.tsx`) scales each pane with
  `scale = min(1, containerWidth / targetWidth)` — width only. At the
  Desktop preset (1440px) the scaled iframe is taller than the pane, so the
  pane becomes an outer scroll container: you can't see the whole app, and
  an outer scroll-sync (React, `programmingRef` guard) exists solely to
  mirror that overflow. That outer sync fights the mirror process's inner
  scroll sync and is half the cause of the scroll flicker — diagnosis:
  `.scratch/live-compare-mirroring/scroll-sync-diagnosis.md`.
- This task is a prerequisite of
  `prompts/live-compare-scroll-sync-rework.md`. Do this one first.
- The diagnosis was written from the feature description, not the code.
  Verify how iframe height and the outer containers actually work today
  before changing them.

## Approach (decided — do not substitute another)
Panes always fit entirely on screen. Scale comes from available width; the
iframe's viewport HEIGHT is derived from available height at that scale, so
the scaled pane fills its box exactly. Outer containers never scroll, and
the outer scroll-sync code is deleted. Inner scrolling (inside the iframes)
is exclusively the mirror's job.

## Implement
1. **Measure with ResizeObserver.** Observe the split container (not just
   `window.resize` — the divergence panel opening, sidebar collapse, and
   toolbar changes must all re-fit). Compute each pane's available box:
   half the container width minus gap, minus the DesktopFrame/PhoneFrame
   chrome (which stays OUTSIDE the scaled region, at constant size, and is
   included in this arithmetic). Coalesce observer callbacks to one rAF.
2. **Fit math.** `scale = min(1, availWidth / presetWidth)`;
   `viewportHeight = floor(availHeight / scale)`. The iframe is fixed at
   `presetWidth × viewportHeight` with `transform: scale(scale)` and
   `transform-origin: top left`. Both panes always get the SAME derived
   viewport height so the comparison stays fair.
3. **Size the wrapper explicitly.** Transforms don't affect layout: the
   wrapper around each iframe must get explicit
   `round(presetWidth * scale) × round(viewportHeight * scale)` dimensions
   plus `overflow: hidden`, or the unscaled box creates phantom overflow
   and scrollbars. Round to whole pixels.
4. **Delete the outer scroll sync.** Remove the pane scroll listeners, the
   `programmingRef` guard, and any pane-level `overflow: auto` — panes are
   `overflow: hidden`. This is load-bearing for the flicker fix, not
   cleanup.
5. **Scale readout.** Per pane (or once, since both match), show
   "1440 × 1012 @ 58%". Below 60%, tint amber with a tooltip suggesting a
   stacked/overlay mode (`prompts/dual-desktop-layout-modes.md` covers
   those; do not implement them here). At `scale = 1` (Mobile preset),
   center the pane and letterbox.
6. **Reclaim chrome.** Auto-collapse the app sidebar while on
   `/live-compare` (restore on leave) and add a fullscreen toggle
   (Fullscreen API) leaving only a slim toolbar — skip if the layout-modes
   task already landed these.
7. **Rendering hygiene.** `contain: layout paint` on the sized wrapper.
   Iframe JSX identity must be stable: memoized, stable keys, `src`
   recomputed only when pane selection or path genuinely changes — never
   per render. Scale/viewport values live in state (they change rarely),
   but nothing on a per-scroll or per-resize-tick path may re-render the
   iframe subtree.

## Constraints
- Never reparent, re-key, or re-append an iframe — that reloads it and
  loses app state. All fitting is CSS on stable elements.
- Works for all four presets with both DesktopFrame and PhoneFrame; the
  ≤ 428px PhoneFrame switch is unchanged.
- React + Tailwind, no new runtime dependencies.
- This becomes the baseline "Side by side" mode for
  `prompts/dual-desktop-layout-modes.md` — keep the pane elements and
  their plumbing (URL/status/mirror hooks) untouched in shape.

## Acceptance criteria
- Desktop preset on a ~1500×850 window: both panes fully visible, full
  derived viewport height, zero page-level or pane-level scrollbars. Only
  content INSIDE the iframes scrolls.
- Resizing the window and toggling the divergence panel re-fit live, with
  no iframe reload (test: enter form state in both apps first; it
  survives).
- Scale badge matches the applied transform, turns amber below 60%; Mobile
  preset renders at 100%, centered.
- The outer scroll-sync code and `programmingRef` no longer exist in
  `live-compare.tsx`.
- Every preset × window size ≥ 1000×700 produces no scrollbar anywhere in
  the Sauce Control page.
