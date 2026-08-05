# Live Compare: scroll-sync flicker diagnosis

Status: diagnosis from the as-built feature description (2026-08-05), not
from reading the code — every claim below should be verified against source
before acting on it. Companion to `brainstorm.md` (this dir) and
`.scratch/live-compare-dual-desktop/brainstorm.md`. Fix prompts:
`prompts/live-compare-auto-fit-layout.md` (run first) and
`prompts/live-compare-scroll-sync-rework.md` (run second).

## Symptoms

- Scrolling flashes and flickers; at its worst the pane looks like it
  contains duplicated elements.
- Sync is intermittent — sometimes B follows A, sometimes nothing.
- Desktop preset (1440px): can't see the whole of either app; panes
  overflow and the outer page scrolls.

## As-built architecture (recap)

Two independent scroll-sync systems run at once:

1. **Outer sync** — `live-compare.tsx` mirrors the panes' outer scroll
   containers in React, guarded by a `programmingRef` boolean.
2. **Inner sync** — `mirror/inject.ts` captures `scroll` inside each
   iframe, ships it over a Playwright `exposeBinding` (CDP round-trip),
   through a latest-wins runner in `mirror/launch.ts`, and replays the
   ratio on the other frame under a `__sauceSuppress` flag.

The outer containers only scroll because the fit math is width-only
(`scale = min(1, containerWidth / targetWidth)`) — at the Desktop preset
the scaled iframe is taller than the pane, so the pane itself becomes a
scroll container.

## Root causes, ranked

1. **Two sync systems fighting.** A wheel gesture over an iframe scrolls
   the iframe's document until it hits an edge, then scroll chaining hands
   the remainder to the outer pane container. One physical gesture thus
   feeds BOTH systems, whose guards know nothing about each other. Each
   system "corrects" the other's pane; each correction re-triggers the
   other system. A pane alternating between two offsets at 30–60 Hz reads
   to the eye as a double exposure — this is the "duplicated elements"
   flicker. The oversized-desktop layout is what arms this failure mode.

2. **Echo guards rely on timing, but scroll events are async.** A
   programmatic `scrollTop` set fires its `scroll` event on a later task.
   Any guard shaped like set-flag → apply → clear-flag (both
   `programmingRef` and `__sauceSuppress`) clears before the event
   dispatches, so replayed scrolls leak back as capture events. With
   continuous input the leak is a feedback loop: stale echoes yank the
   source pane backwards (rubber-banding).

3. **CDP on the hot path.** Every scroll event pays an
   `exposeBinding` round-trip plus a queued `frame.evaluate` — each is
   multiple CDP messages, ~10–50 ms. Scroll fires at 60 Hz. Latest-wins
   coalescing helps the replay side but the capture side still floods the
   channel, so replays land stale; combined with (2), stale echoes are
   what the source pane receives back.

4. **Missed inner containers.** `scroll` does not bubble. If capture is a
   window-level (non-capture-phase) listener, scrolls of `overflow: auto`
   descendants are never seen — "sometimes it doesn't sync at all" when
   the scrolling element is an inner region, not the document.

5. **Smooth scrolling on replay.** If a target app sets
   `scroll-behavior: smooth`, a replayed `scrollTo` animates for hundreds
   of ms, emitting a long scroll-event stream — an echo storm against any
   timing-based guard.

6. **Divergence theatrics per scroll event.** Selector misses during
   scroll replay flash red outlines and append divergence entries per
   event — literal flashing during scroll, plus unbounded log growth.

## Decided fix shape

- **Layout first**: fit both dimensions (scale from width, derive the
  viewport height from available height). Panes never overflow → the
  outer scroll containers cease to exist → delete the outer sync
  entirely. Half the failure class dies with it. See
  `prompts/live-compare-auto-fit-layout.md`.
- **Scroll leaves the CDP path**: injected capture posts rAF-coalesced
  ratio frames to the parent page via `postMessage`; the parent relays to
  the sibling iframe; an injected applier applies with
  `behavior: 'instant'`. Sub-frame latency, no queue, no round-trips.
  Playwright keeps what genuinely needs trusted events: clicks, typing,
  keys, navigation. See `prompts/live-compare-scroll-sync-rework.md`.
- **Echo prevention becomes structural, not temporal**: an ownership
  lease (the pane receiving real user input — wheel/touch/key — owns
  scroll for ~400 ms, renewed per input; the non-owner never reports, an
  owner never applies) plus positional dedup (skip reporting positions
  within ε of the last remotely-applied one). Neither depends on event
  timing, so async scroll dispatch can't leak.
