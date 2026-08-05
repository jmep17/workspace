# Plan 002: Rework Live Compare scroll sync — single owner, off-CDP, echo-proof

> **Executor instructions**: Follow this plan step by step. Run every
> verification command and confirm the expected result before moving to the
> next step. If anything in the "STOP conditions" section occurs, stop and
> report — do not improvise. When done, update the status row for this plan in
> `plans/README.md`.
>
> **Read this first — the plan was written without repository access.** The
> advisor who wrote this plan could not read the Sauce Control source (it lives
> on a machine the advisor cannot reach). Every statement about the current code
> is an **assumption sourced from the feature description**, not a verified
> excerpt. Step 0 verifies each assumption against the real code *before* any
> edit. Treat a failed assumption as a STOP condition unless this plan says how
> to adapt.
>
> **Drift check**: not applicable — no commit SHA of the target repo is known.
> Step 0 replaces it. Do not skip Step 0.

## Status

- **Priority**: P1
- **Effort**: L
- **Risk**: HIGH (rewrites the hot path of a real-time sync system; the failure
  modes are subtle — feedback loops, dropped frames, silent postMessage
  rejection)
- **Depends on**: `plans/001-live-compare-auto-fit-layout.md` — **hard
  dependency, must be DONE first**
- **Category**: bug + tech-debt
- **Planned at**: workspace repo commit `063aad4`, 2026-08-05. The *target*
  repo's commit is unknown; Step 0 records it.
- **Source prompt**: `prompts/live-compare-scroll-sync-rework.md` in this
  workspace repo. This plan supersedes it as the executable artifact — same
  decided approach, plus verification gates, discovery steps, and the
  corrections listed below.

## Why this matters

Live Compare drives two worktrees of the same app side by side (pane A →
`localhost:4001`, pane B → `localhost:4002`) so one manual walkthrough exercises
both branches. Scroll sync is the part users touch constantly, and it is
visibly broken: scrolling flickers and rubber-bands, panes look like they show
duplicated elements, and sync is intermittent — sometimes B follows A,
sometimes nothing happens.

Four causes, from `.scratch/live-compare-mirroring/scroll-sync-diagnosis.md`:

1. **Timing-based echo guards cannot work.** A programmatic `scrollTop` write
   fires its `scroll` event on a *later* task. Any guard shaped as
   set-flag → apply → clear-flag (`__sauceSuppress`, and the now-deleted
   `programmingRef`) has already cleared by the time the event dispatches, so
   every replayed scroll leaks back in as a capture. With continuous input that
   is a feedback loop: stale echoes yank the source pane backwards.
2. **CDP is on the hot path.** Each scroll event pays an `exposeBinding`
   round-trip plus a queued `frame.evaluate` — several CDP messages, ~10–50 ms
   each, against an event that fires at 60 Hz. Replays land stale; echoes land
   staler.
3. **`scroll` does not bubble.** A window-level, non-capture listener never
   sees scrolls of `overflow: auto` descendants — the "sometimes it doesn't
   sync at all" case.
4. **Divergence theatrics per scroll event.** Selector misses during scroll
   replay flash red outlines and append divergence entries per event: literal
   flashing while scrolling, plus unbounded log growth.

Plan 001 removed the competing *outer* scroll sync. This plan fixes what
remains: it takes scroll off CDP entirely and replaces temporal echo guards
with structural ones, so the failure mode cannot recur by timing.

## The decided approach (do not substitute another)

Scroll never traverses Playwright/CDP again.

```
iframe A document                parent page (:4000)              iframe B document
─────────────────                ───────────────────              ─────────────────
capture listener                  message listener                 applier
(document, capture,               validates source+origin          scrollTo(...,
 passive)                         +shape, checks mirror             behavior:'instant')
      │                           mode, forwards to the                  ▲
      │  postMessage              OTHER pane only                        │
      └────── rAF-coalesced ────► ──────────────────────────────────────┘
             ratio frame
```

- **Capture** posts rAF-coalesced *ratio* frames to `window.parent`.
- **Relay** (`live-compare.tsx`) forwards to the sibling iframe, gated on the
  current mirror mode. Blocked frames are **dropped, never queued**.
- **Applier** applies with `behavior: 'instant'`.
- **Echo prevention is structural**: an ownership lease (the pane receiving
  real user input owns scroll for ~400 ms; the non-owner never reports, an
  owner never applies) plus positional dedup (never report a position within ε
  of the last remotely-applied one). Neither depends on event timing, so async
  scroll dispatch cannot leak.
- **Playwright keeps everything that needs trusted events**: clicks, typing,
  control keys, focus, navigation. `__sauceSuppress` survives for those and
  only those.

## Corrections and additions to the source prompt

Apply these; they differ from or add to
`prompts/live-compare-scroll-sync-rework.md` on purpose.

1. **Do not hardcode `https://localhost:4000` as the parent origin.** The
   source prompt writes `https`; the rest of the feature description refers to
   the sauce-control server as plain `localhost:4000`. If the scheme is wrong,
   every `postMessage` is silently discarded by the browser — the feature dies
   quietly with only a console warning. **Pass the parent origin into the
   injected script at `addInitScript` time** (it is known at launch), read it
   from a single injected constant, and verify the real scheme in Step 0.
   Same for the per-pane origins used by the relay.
2. **Guard against divide-by-zero in the ratio math, on both sides.** When
   `scrollSize - clientSize === 0` the container is unscrollable: report ratio
   `0`, and on apply, skip entirely rather than computing `ratio * 0`. Without
   the guard the capture side emits `NaN` and the applier writes `NaN`, which
   Chromium coerces to `0` — a page that silently jumps to the top.
3. **"Both panes owned at once" is correct behavior, not a bug to fix.** If the
   user scrolls both panes within the same lease window, both are owners, both
   ignore incoming frames, and the panes diverge until one goes quiet. That is
   the deterministic conflict resolution the design chose (local user always
   wins). Say so in a code comment so the next maintainer does not "fix" it
   into an oscillation.
4. **Install-once guard in the injected script.** `addInitScript` runs per
   document, but any second injection path (manual re-inject, a re-attached
   frame) would double-register listeners and double-report. Bail early on
   `window.__sauceScrollInstalled`, and set it after install.
5. **The relay reads the mirror mode from a ref, never from render state.** The
   `message` handler must not close over a state value, or it will act on a
   stale mode. Keep a `modeRef` updated by a small effect, and register the
   `message` listener exactly once (empty dependency array) with a cleanup that
   removes it.
6. **Dedup has a known, accepted cost**: a genuine user scroll of less than 2px
   within 250 ms of a remote apply is dropped. That is the right trade; note it
   in a comment so nobody widens the epsilon to "fix" a non-problem.
7. **State the `behavior: 'instant'` reason in the code**, not just the plan: a
   target app setting `scroll-behavior: smooth` turns one apply into a
   hundreds-of-ms event stream — an echo storm. `'instant'` is the explicit
   opt-out and is supported in the Playwright-driven Chromium.

## Current state — ASSUMPTIONS to verify in Step 0

Everything here is unverified. `A1`…`A9` are referenced by the STOP conditions.

- **A1** — Plan 001 has landed: there is no outer scroll sync in
  `live-compare.tsx`, no `programmingRef`, and the panes are `overflow: hidden`.
- **A2** — `mirror/inject.ts` is a script injected into both target documents
  via Playwright `addInitScript`, and it currently captures `scroll` and
  reports it through a binding named `__sauceScrollReport` (or similar).
- **A3** — `mirror/launch.ts` launches Chromium (with `--disable-web-security`,
  per the click-mirroring design), registers the `exposeBinding`s, and runs
  replays through a latest-wins runner (`createLatestWinsRunner` or similar).
- **A4** — `__sauceSuppress` is a per-document flag used as an echo guard for
  all mirrored interactions, scroll included.
- **A5** — `buildSelector` exists in the injected script and produces a
  data-testid → id → CSS-path selector, with a test file
  `build-selector.test.ts`.
- **A6** — There is a Playwright E2E spec at `mirror/__tests__/inject.spec.ts`.
- **A7** — Mirror modes are `both` / `a-to-b` / `b-to-a` / `off`, and a
  `MirrorStatus` component polls the current mode from the status server.
- **A8** — There is a divergence panel/log that the mirror writes to on
  selector misses, and it flashes outlines in the target document.
- **A9** — `installKeyCapture` (or equivalent) replays non-printable keys
  through Playwright.

## Commands you will need

The target repo's toolchain is unknown to this plan. Discover it in Step 0 and
**fill this table in, in the plan file itself**, before Step 1:

| Purpose         | Command                        | Expected on success |
|-----------------|--------------------------------|---------------------|
| Package manager | _fill in_ (`pnpm`/`npm`/`bun`) | —                   |
| Typecheck       | _fill in_                      | exit 0, no errors   |
| Lint            | _fill in_                      | exit 0              |
| Unit tests      | _fill in_                      | all pass            |
| E2E (Playwright)| _fill in_                      | all pass            |
| Dev / launch    | _fill in_ (how to start sauce-control + both worktree apps) | all three serve |

Discovery:

```sh
cat package.json | sed -n '/"scripts"/,/}/p'
ls playwright.config.* vitest.config.* jest.config.* 2>/dev/null
ls mirror/ mirror/__tests__/ 2>/dev/null
```

## Scope

**In scope**:

- `mirror/inject.ts` — capture, ownership lease, dedup, applier
- `mirror/launch.ts` — delete the scroll binding, replay, and runner usage;
  inject the parent origin constant
- `app/live-compare/live-compare.tsx` — the relay (`message` listener + refs)
- New pure-helper module for lease / ratio / dedup logic, placed beside
  `buildSelector` and its test, matching that file's export and test style
- `mirror/__tests__/inject.spec.ts` — new E2E cases
- New unit test file beside `build-selector.test.ts`

**Out of scope — do not touch even though they look related**:

- Click, typing, control-key, focus, and navigation mirroring, and
  `__sauceSuppress` as used by them. `__sauceSuppress` survives; it just stops
  being used for scroll.
- The divergence panel itself, and every status-server endpoint. Scroll simply
  stops writing to the panel; the panel's code does not change.
- The layout/fit code from plan 001. If scroll work seems to need layout
  changes, that is a signal something is wrong — see STOP conditions.
- Any change to which window the user drives: capture and applier live only in
  the Playwright-driven Chromium; the relay in `live-compare.tsx` must be inert
  in an ordinary tab (no frames ever post to it there).
- New runtime dependencies.

## Git workflow

- Branch: `advisor/002-scroll-sync-rework` (or the repo's own convention from
  `git log --oneline -20`).
- Commit per step. Match the repo's observed commit-message style.
- Do not push and do not open a PR unless the operator asks.

---

## Steps

### Step 0: Verify assumptions and record the ground truth

Do not edit anything. Produce a written record (include it in your final
report).

```sh
git rev-parse --short HEAD
git log --oneline -20
ls mirror/ app/live-compare/
grep -rn "addEventListener('scroll'\|addEventListener(\"scroll\"" mirror/ app/
grep -rn "__sauceScrollReport\|exposeBinding\|createLatestWinsRunner" mirror/
grep -rn "__sauceSuppress" mirror/ app/
grep -rn "buildSelector" mirror/
grep -rn "localhost:400\|4000\|4001\|4002" mirror/ app/ | head -30
grep -rn "programmingRef\|scrollTop\|scrollLeft" app/live-compare/
grep -rn "both\|a-to-b\|b-to-a" app/ | grep -i mirror | head -20
```

Record, with `file:line`:

1. **Whether plan 001 landed** (A1): no `programmingRef`, no pane-level
   `overflow: auto`, no outer scroll listeners in `live-compare.tsx`. If it has
   not landed, **STOP** — this plan's premise is that the only remaining
   scrolling is inside the iframes.
2. Exactly how scroll capture is attached today (A2): which target, which
   phase, `passive` or not, and what it sends.
3. **Where `__sauceSuppress` is set and cleared** (A4) — every site. The
   diagnosis singles this out as the thing to read before touching anything.
4. The scroll path through `mirror/launch.ts` (A3): binding name, replay
   function, runner, and whether anything *other than scroll* uses the runner
   (that decides whether it gets deleted or kept).
5. **The real scheme, host, and port of the parent page and of each pane**
   (correction #1) — `http` or `https`, and how each is configured. Quote the
   line where each origin is defined.
6. `buildSelector`'s exact signature and its test file's location and style
   (A5).
7. The E2E spec's location, how it launches the app, and how it drives input
   (A6).
8. How mirror mode reaches the client today (A7): does `MirrorStatus` hold it
   in local state, and is there shared state to lift it into?
9. What the divergence logger's entry point is called, and where the applier
   would otherwise call it (A8).
10. Where `installKeyCapture` replays keys (A9).

**Verify**: all ten answered with citations, and A1 confirmed true.

### Step 1: Extract the pure helpers and unit-test them first

Write these as plain, dependency-free functions in a new module beside
`buildSelector`, and test them before wiring anything. Doing this first means
the risky integration in later steps sits on logic that is already proven.

- `toRatio(pos, scrollSize, clientSize)` → `0` when
  `scrollSize - clientSize <= 0`, else `pos / (scrollSize - clientSize)`
  (correction #2).
- `fromRatio(ratio, scrollSize, clientSize)` → `null` when unscrollable, else
  `ratio * (scrollSize - clientSize)`.
- `createOwnershipLease(durationMs = 400)` → `{ renew(now), isOwner(now) }`.
  Time is a **parameter**, never read inside the helper — that is what makes it
  testable.
- `shouldSkipReport({ pos, lastApplied, now, epsilonPx = 2, maxAgeMs = 250 })`
  → boolean.

**Unit tests** (model on `build-selector.test.ts` — match its runner, imports,
and naming):

- `toRatio` on an unscrollable container → `0`, not `NaN`.
- `toRatio` at top / middle / bottom → `0`, `~0.5`, `1`.
- `fromRatio` round-trips `toRatio` within 1px for several sizes.
- `fromRatio` on an unscrollable container → `null`.
- Lease: not owner at start; owner after `renew(t)`; still owner at
  `t + 399`; not owner at `t + 401`; renewing at `t + 300` extends to `t + 700`.
- `shouldSkipReport`: within 2px and 250 ms → `true`; within 2px but 300 ms old
  → `false`; 5px away → `false`; no `lastApplied` → `false`.

**Verify**: `<unit test command>` → all pass, including the new file.

### Step 2: Capture — one document-level listener, ratio frames, rAF-coalesced

In `mirror/inject.ts`:

- Bail out immediately if `window.__sauceScrollInstalled` is set; set it after
  install (correction #4).
- One listener: `document.addEventListener('scroll', handler, { capture: true,
  passive: true })`. Capture phase is required — `scroll` does not bubble, so
  only the capture phase sees scrolls of inner `overflow: auto` containers as
  well as the document.
- Resolve the container: `event.target === document` → the window /
  `document.scrollingElement`, keyed `'__window'`; otherwise the element itself,
  keyed by `buildSelector(el)`.
- Coalesce **per container** to at most one message per animation frame: keep a
  `Map<key, latestPayload>`, schedule one `requestAnimationFrame` if none is
  pending, and flush the map inside it.
- Payload:
  `{ type: 'sauce:scroll', selector: string | '__window', ratioX, ratioY }`.
- Post with `window.parent.postMessage(payload, PARENT_ORIGIN)` where
  `PARENT_ORIGIN` is the injected constant from Step 4 — never `'*'`
  (correction #1).

**Verify**: `<typecheck>` → exit 0. With the mirror running, open the target
document's console and confirm scroll of both the window and an inner
`overflow: auto` region each produce messages (temporarily log them; remove the
log before committing).

### Step 3: Report only while owner, plus Alt-pause

Still in `mirror/inject.ts`:

- Ownership is taken on **trusted user input only**: `wheel`, `touchstart`,
  `mousedown`, and `keydown` of a scroll key (arrows, PageUp/PageDown, Home,
  End, and Space when the event target is not an input/textarea/contenteditable).
  Register these as `{ capture: true, passive: true }`.
- Each such event calls `lease.renew(now)`. Trackpad momentum keeps emitting
  `wheel`, so the lease self-renews through a flick.
- The scroll capture handler reports **only while `lease.isOwner(now)`**.
- Alt-pause: track Alt locally with `keydown`/`keyup` and skip reporting while
  held. Local only — no server round-trip.
- Add the comment required by correction #3: both panes may hold ownership
  simultaneously, and that is intended.

**Verify**: `<typecheck>` → exit 0. Manually: programmatically scrolling the
document from the console (`window.scrollTo(0, 500)`) produces **no** outgoing
message, because no user input took the lease. A wheel scroll does.

### Step 4: Inject the parent origin and delete scroll from the CDP path

In `mirror/launch.ts`:

- Pass the parent page's real origin (from Step 0, item 5) into the injected
  script — e.g. as an `addInitScript` argument assigned to a single constant
  the inject module reads. Do not hardcode a scheme.
- Delete the `__sauceScrollReport` binding, the scroll replay function, and its
  latest-wins runner usage. Delete `createLatestWinsRunner` itself **only if
  Step 0 item 4 showed nothing else uses it**.
- Leave every other binding, and `__sauceSuppress` for clicks/typing/keys/
  navigation, untouched.

**Verify**:

```sh
grep -rn "__sauceScrollReport" .        # → no matches
grep -rn "createLatestWinsRunner" .     # → no matches, OR only non-scroll uses
git diff --stat                          # → only in-scope files
```

Then `<typecheck>` and `<lint>` → exit 0.

### Step 5: Relay in `live-compare.tsx`

Add a single `message` listener. It must:

- Accept a frame only when **all** of: `event.source` is one of the two
  iframes' `contentWindow`; `event.origin` equals that pane's known origin; and
  `event.data` has the expected shape (`type === 'sauce:scroll'`, a string
  `selector`, finite numeric `ratioX`/`ratioY`). Reject silently otherwise.
- Consult the current mirror mode from a **ref** (correction #5) and forward to
  the **other** pane's `contentWindow` with that pane's explicit target origin:
  - `both` → forward in both directions
  - `a-to-b` → forward only A → B
  - `b-to-a` → forward only B → A
  - `off` → drop
- **Drop blocked frames, never queue them.** Queuing causes a snap-back when
  the mode changes or Alt is released.
- Touch **no React state** on this path — refs only. Register once with an
  empty dependency array; remove the listener in the cleanup.

If the mode currently lives only inside `MirrorStatus` local state (Step 0 item
8), lift it into shared state or a context and mirror it into `modeRef` with a
small effect. Keep that change minimal — it is plumbing, not a redesign.

**Verify**: `<typecheck>` and `<lint>` → exit 0; and

```sh
grep -n "setState\|useState" app/live-compare/live-compare.tsx
```

→ confirm by reading that none of the hits sit on the message-handling path.

### Step 6: Applier

In `mirror/inject.ts`, handle relayed messages:

- Accept only from `window.parent`, with `event.origin === PARENT_ORIGIN`, and
  with the same shape validation as the relay.
- **If this frame is currently owner, ignore the frame entirely** — the local
  user wins.
- Resolve the container (window or `document.querySelector(selector)`); on a
  miss, increment a local counter and return. **Never flash an outline, never
  write to the divergence log** (A8). Scrolling must produce zero divergence
  entries.
- Compute `target = fromRatio(...)`; if `null` (unscrollable), return.
- If `|target - current| < 1px`, return.
- Otherwise `container.scrollTo({ top, left, behavior: 'instant' })`, with the
  comment from correction #7 explaining why `'instant'` is explicit.
- Record `lastApplied` for that container as `{ pos, t }`, feeding
  `shouldSkipReport` in Step 7.

**Verify**: `<typecheck>` → exit 0; manual wheel scroll in A visibly moves B.

### Step 7: Positional dedup — belt and braces

Wire `shouldSkipReport` into the capture handler from Step 2: skip reporting
when the current position is within 2px of that container's `lastApplied` and
that record is under 250 ms old. Add the comment from correction #6.

This is redundant with ownership by design: it means even an ownership edge
case cannot echo a remotely-applied position back.

**Verify**: the echo-probe E2E case in Step 9 is the real gate for this step.

### Step 8: Keyboard-scroll double-apply check

`installKeyCapture` replays non-printable keys through Playwright. Synthetic key
events are untrusted, so they cannot natively scroll the destination document —
scroll position must arrive **only** through the positional channel built here.

Verify this by hand first (PageDown in A → B moves exactly once, to the
matching ratio, with no second nudge), then pin it with the E2E case in Step 9.

**If B moves twice**, the destination is scrolling from both the replayed key
and the ratio frame. Report it rather than patching around it — the fix depends
on facts from Step 0 item 10.

### Step 9: E2E tests

Extend `mirror/__tests__/inject.spec.ts` (match its existing setup and
helpers). Add:

- **(a) Echo probe** — `mouse.wheel` on A, let it settle, then assert B's ratio
  is within 0.5% of A's **and A's own position is unchanged from what the user
  input produced**. The A-unchanged assertion is the one that catches feedback
  loops; do not omit it.
- **(b) Inner container** — an `overflow: auto` list or modal body syncs, not
  just the window.
- **(c) Mode gating** — in `a-to-b`, scrolling B leaves A still.
- **(d) Alt-pause** — with Alt held the panes scroll independently, and
  releasing Alt causes no snap-back (assert positions immediately after
  release).
- **(e) Keyboard** — PageDown in A moves B once, to the matching ratio.
- **(f) Zero divergence traffic** — after a scroll burst, the divergence log
  has no new entries.

**Verify**: `<e2e command>` → all pass, including the existing cases.

---

## Test plan

Summary of what the steps above produce:

- **Unit** (Step 1): `toRatio`, `fromRatio`, lease, `shouldSkipReport` — pure,
  time injected as a parameter, modeled on `build-selector.test.ts`.
- **E2E** (Step 9): six cases added to `mirror/__tests__/inject.spec.ts`.
- **Manual acceptance** (run all of these):

| Scenario | Expect |
|---|---|
| 5 s continuous wheel in A | B tracks within a frame or two; neither pane flickers, jumps, or ghosts; after stopping, ratios match within 0.5%; A never moved except by your input |
| Same, B → A | symmetric |
| Alternate input rapidly between A and B | ownership hands over cleanly; no oscillation, no fighting |
| Scroll an inner `overflow: auto` region | syncs; window scroll also syncs; both wheel- and keyboard-initiated |
| Hold Alt, scroll both | panes scroll independently; releasing Alt replays nothing |
| Each mirror mode | scroll gating matches click gating exactly |
| Scroll burst, then check | zero divergence-panel entries, zero outline flashes |
| Mirror process log during a scroll burst | zero scroll traffic reaches it |

## Done criteria

All must hold:

- [ ] `<typecheck command>` exits 0
- [ ] `<lint command>` exits 0
- [ ] `<unit test command>` passes, including the new pure-helper tests
- [ ] `<e2e command>` passes, including the six new cases and every pre-existing
      case in `inject.spec.ts`
- [ ] `grep -rn "__sauceScrollReport" .` → no matches
- [ ] `grep -rn "createLatestWinsRunner" .` → no matches, or only uses unrelated
      to scroll (state which in your report)
- [ ] `grep -rn "'\*'" mirror/ app/live-compare/` → no `postMessage` uses a
      wildcard target origin
- [ ] `__sauceSuppress` still exists and is still used by click/typing/key/
      navigation mirroring (`grep -rn "__sauceSuppress" mirror/`)
- [ ] A scroll burst produces zero new divergence-panel entries
- [ ] The mirror process log shows zero scroll traffic during a scroll burst
- [ ] `git status --short` → only in-scope files modified
- [ ] `plans/README.md` status row updated

## STOP conditions

Stop and report — do not improvise — if:

- **Plan 001 has not landed** (A1 false): an outer scroll sync, a
  `programmingRef`, or a pane-level `overflow: auto` still exists. Fix that
  first; this plan assumes the only scrolling left is inside the iframes.
- **The parent or pane origins cannot be determined** (Step 0 item 5). Guessing
  the scheme means every `postMessage` is silently dropped, and the bug looks
  identical to "the feature doesn't work" — do not guess.
- **`createLatestWinsRunner` has non-scroll users** and deleting it would break
  them. Keep it, note it, move on — but say so explicitly.
- **B moves twice on a keyboard scroll** (Step 8) and the second move's source
  is not obvious in one focused look.
- **The echo probe (Step 9a) shows A's position changing after settle.** That is
  the original bug surviving the rewrite; report what you observed rather than
  adding a timing guard — a timing-based echo guard is exactly what this design
  forbids.
- The change appears to require editing the click/typing/navigation mirroring,
  the divergence panel internals, the status-server endpoints, or plan 001's
  layout code.
- A step's verification fails twice after a reasonable fix attempt.

## Constraints (non-negotiable)

- Every listener on the hot path is `passive: true`. No `preventDefault`
  anywhere in this code.
- **No timing-based echo guard for scroll, anywhere.** If a fix seems to need
  "clear the flag after the event fires", the design is wrong — use ownership
  and dedup.
- Ratio mapping, never pixels: the branches legitimately differ in content
  height, which is the entire point of comparing them. ε-tolerance on both
  capture and apply.
- `addInitScript` re-runs per document (HMR, hard navigation): all guard state
  is per-document and must reset cleanly. No module-level state that survives a
  navigation is acceptable.
- Capture and applier live only in the Playwright-driven Chromium, as today.
  The relay in `live-compare.tsx` is inert in an ordinary tab because no frames
  ever post to it there. Which window the user drives does not change.
- Click, typing, control-key, focus, and navigation mirroring, `__sauceSuppress`
  for them, the divergence panel for them, and all status-server endpoints stay
  untouched.

## Maintenance notes

For whoever owns this next:

- **The reason this design exists is that timing guards cannot work here.** A
  programmatic scroll dispatches its `scroll` event on a later task, so
  set-flag/clear-flag around an apply always leaks. If someone later reports an
  echo, the answer is a gap in ownership or dedup — never a new flag or a
  `setTimeout`.
- **What a reviewer should scrutinize**: (a) no `postMessage` uses `'*'`, and
  every inbound message validates source, origin, and shape; (b) nothing on the
  relay path sets React state or closes over state instead of a ref; (c) the
  applier never touches the divergence log; (d) `passive: true` on every hot-path
  listener.
- **This unblocks the layout-modes work**
  (`prompts/dual-desktop-layout-modes.md`). Overlay and blink modes stack the
  panes; scroll sync between overlaid panes uses this same channel, and the
  ownership lease is what keeps the hidden pane from fighting the visible one.
- **Deferred on purpose**: surfacing the applier's selector-miss counter as a
  UI badge. The counter must exist (Step 6) so the information is not lost, but
  presenting it is a separate, cosmetic change.
- **Interaction with future mirroring work**: the interaction-mirroring ideas in
  `.scratch/live-compare-mirroring/brainstorm.md` (input, change, focus, submit)
  all stay on the Playwright path because they need trusted events. Scroll is
  deliberately the one thing that left. Do not "unify" them back onto one
  transport without redoing this analysis.
