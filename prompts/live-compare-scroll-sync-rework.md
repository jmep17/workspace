# Task: Rework Live Compare scroll sync — single owner, off-CDP, echo-proof

## Context
- Builds directly on `prompts/live-compare-auto-fit-layout.md` — that task
  must be done first (it deletes the competing outer scroll sync; after it,
  the only scrolling is inside the iframes).
- Symptoms: scrolling flickers and rubber-bands, panes look like they show
  duplicated elements, sync is intermittent. Full root-cause analysis:
  `.scratch/live-compare-mirroring/scroll-sync-diagnosis.md`. Compact form:
  - Echo guards (`__sauceSuppress`, previously `programmingRef`) are
    timing-based, but programmatic scrolls fire their `scroll` event on a
    LATER task — replayed scrolls leak back as captures and feedback-loop.
  - Every scroll event round-trips CDP (`exposeBinding` → queue →
    `frame.evaluate`) at 60 Hz; replays land stale, echoes land staler.
  - `scroll` doesn't bubble, so inner `overflow: auto` containers are
    likely never captured — the "sometimes it doesn't sync at all" case.
  - Selector misses during scroll flash outlines and append divergences
    per event — literal flashing while scrolling.
- The diagnosis was written from the feature description, not the code.
  Verify each claim against `mirror/inject.ts` / `mirror/launch.ts` before
  changing code (especially how scroll capture is attached and where
  `__sauceSuppress` is cleared).

## Approach (decided — do not substitute another)
Scroll never traverses Playwright/CDP again. The injected capture posts
rAF-coalesced ratio frames to the parent page (`postMessage`); the parent
(`live-compare.tsx`) relays to the sibling iframe, gated on mirror mode; an
injected applier applies them with `behavior: 'instant'`. Echo prevention
becomes structural — an ownership lease plus positional dedup — never a
set-flag/clear-flag around the apply. Playwright keeps everything that
needs trusted events: clicks, typing, control keys, focus, navigation.
`__sauceSuppress` survives only for those.

## Implement
1. **Capture (`mirror/inject.ts`).** One document-level `scroll` listener,
   `{ capture: true, passive: true }` (scroll doesn't bubble; capture
   phase sees window AND inner containers). Resolve the scroll container:
   `event.target === document` → window/`scrollingElement`, else the
   element itself (reuse `buildSelector` for it). Coalesce per container
   to at most one message per animation frame. Payload:
   `{ type: 'sauce:scroll', selector | '__window', ratioX, ratioY }` where
   `ratio = pos / (scrollSize - clientSize)` (0 when unscrollable). Post
   to `window.parent` with the parent's explicit origin
   (`https://localhost:4000`), not `'*'`.
2. **Report only when owner.** A frame becomes scroll-owner on trusted
   user input — `wheel`, `touchstart`, `mousedown`, or `keydown` of a
   scroll key (arrows, PageUp/Down, Home/End, Space outside inputs) — via
   passive capture listeners. Ownership is a ~400 ms lease renewed on each
   input (trackpad momentum keeps emitting `wheel`, so it self-renews).
   The capture handler reports scroll events only while owner. Alt-pause:
   track Alt locally with `keydown`/`keyup` and skip reporting while held
   — no server round-trip needed.
3. **Relay (`live-compare.tsx`).** A `message` listener that accepts
   `sauce:scroll` only when `event.source` matches one of the two iframes'
   `contentWindow` (also check `event.origin` against the pane's known
   origin), then forwards to the OTHER pane's `contentWindow` with its
   explicit target origin — respecting the current mirror mode
   (`both`/`a-to-b`/`b-to-a`/`off`; the mode MirrorStatus already polls —
   lift it into shared state if needed). Blocked frames are DROPPED, never
   queued — no snap-back on mode change or Alt release. Bare listener +
   refs; nothing on this path may set React state.
4. **Applier (`mirror/inject.ts`).** On a relayed message (accept only
   from `window.parent`, correct origin, correct shape): resolve the
   container (window or selector), compute
   `target = ratio * (scrollSize - clientSize)`, skip if
   `|target - current| < 1px`, else
   `scrollTo({ top, left, behavior: 'instant' })` — explicit `instant`
   because a target app may set `scroll-behavior: smooth`, which would
   turn one apply into a hundreds-of-ms event stream. Record
   `lastApplied` per container `{ pos, t }`. While this frame is owner,
   IGNORE incoming frames (local user wins — deterministic conflict
   resolution when both panes get input).
5. **Positional dedup (belt and braces).** The capture handler also skips
   reporting when the current position is within 2 px of `lastApplied`
   (and it is < 250 ms old) — so even an ownership edge case can't echo a
   remotely-applied position back.
6. **Remove scroll from the CDP path (`mirror/launch.ts`).** Delete the
   `__sauceScrollReport` binding, the scroll replay, and its latest-wins
   runner usage (delete `createLatestWinsRunner` if nothing else uses it).
   Scroll selector misses in the applier: increment a local counter,
   optionally surface as a small badge — but never flash outlines and
   never write to the divergence log. Scrolling must produce zero
   divergence entries.
7. **Keyboard-scroll double-apply check.** `installKeyCapture` replays
   non-printable keys; synthetic key events are untrusted so they cannot
   natively scroll the destination — scroll position must arrive ONLY via
   the positional channel. Verify, and pin with a test (PageDown in A: B
   moves once, to the matching ratio).
8. **Tests.** Extract ownership lease, ratio math, and dedup as pure
   helpers and unit-test them beside `build-selector.test.ts`. Extend
   `mirror/__tests__/inject.spec.ts`: (a) `mouse.wheel` on A → B
   converges to ±0.5% ratio and A's position is unchanged after settling
   (echo probe); (b) inner `overflow: auto` container syncs; (c)
   `a-to-b` mode: scrolling B leaves A still; (d) Alt held: independent
   scrolling, release causes no snap-back.

## Constraints
- All listeners on the hot path are `passive: true`; no `preventDefault`.
- No timing-based echo guard for scroll anywhere — if a fix needs "clear
  the flag after the event fires", the design is wrong; use
  ownership/dedup.
- Ratio mapping, never pixels — the branches legitimately differ in
  content height. ε-tolerance on both capture and apply.
- `addInitScript` re-runs per document (HMR, hard nav): all guard state is
  per-document and must reset cleanly.
- Capture/applier live only in the Playwright-driven Chromium, same as
  today; the relay code in `live-compare.tsx` is inert in an ordinary tab
  (no frames ever post). No behavior change for which window the user
  drives.
- Click/typing/key/navigation mirroring, `__sauceSuppress` for them, the
  divergence panel for them, and all status-server endpoints stay
  untouched.

## Acceptance criteria
- 5 s of continuous wheel scrolling in A: B tracks within a frame or two,
  neither pane flickers, jumps, or ghosts; after stopping, ratios match
  within 0.5% and A never moved except by the user's own input. Symmetric
  for B → A.
- Rapidly alternating scroll input between A and B hands ownership over
  cleanly — no oscillation, no fighting.
- Inner scrollable regions (an `overflow: auto` list or modal body) sync;
  window scroll syncs; both keyboard- and wheel-initiated.
- Alt held: panes scroll independently; releasing Alt does not replay
  stale positions.
- Mirror modes gate scroll direction exactly like clicks.
- Scrolling generates zero divergence-panel entries and zero outline
  flashes, and the mirror process receives zero scroll traffic (verify by
  log).
- Entire existing E2E suite (`inject.spec.ts`) still passes.
