# Plan 001: Auto-fit Live Compare panes in both dimensions and delete the outer scroll sync

> **Executor instructions**: Follow this plan step by step. Run every
> verification command and confirm the expected result before moving to the
> next step. If anything in the "STOP conditions" section occurs, stop and
> report — do not improvise. When done, update the status row for this plan in
> `plans/README.md`.
>
> **Read this first — the plan was written without repository access.** The
> advisor who wrote this plan could not read the Sauce Control source (it lives
> on a machine the advisor cannot reach). Every statement about the current code
> is therefore an **assumption sourced from the feature description**, not a
> verified excerpt. Step 0 exists to verify each assumption against the real
> code *before* any edit. Treat a failed assumption as a STOP condition unless
> this plan explicitly says how to adapt.
>
> **Drift check**: not applicable — no commit SHA of the target repo is known.
> Step 0 replaces it. Do not skip Step 0.

## Status

- **Priority**: P1
- **Effort**: M
- **Risk**: MED (layout rewrite on a live feature; the main hazard is
  accidentally reloading the iframes, which destroys in-app state)
- **Depends on**: none
- **Blocks**: the scroll-sync rework described in
  `prompts/live-compare-scroll-sync-rework.md`, and the layout-modes work in
  `prompts/dual-desktop-layout-modes.md`
- **Category**: bug (layout) + tech-debt (deletes a competing sync system)
- **Planned at**: workspace repo commit `063aad4`, 2026-08-05. The *target*
  repo's commit is unknown; Step 0 records it.
- **Source prompt**: `prompts/live-compare-auto-fit-layout.md` in this
  workspace repo. This plan supersedes it as the executable artifact — it keeps
  the same decided approach and adds verification gates, discovery steps, and
  three math/lifecycle corrections (see "Corrections to the source prompt").

## Why this matters

Live Compare shows two worktrees of the same app side by side, each in an
iframe (pane A → `localhost:4001`, pane B → `localhost:4002`). Each pane is
scaled to fit with `scale = min(1, containerWidth / targetWidth)` — width only.
At the Desktop preset (1440px wide) the scaled iframe is *taller* than the pane
box, so the pane itself becomes a scroll container. Two consequences:

1. You cannot see either app whole, which defeats the point of a side-by-side
   comparison tool.
2. A second, outer scroll-sync system exists in `live-compare.tsx` purely to
   mirror that overflow between panes. It fights the inner scroll sync that the
   mirror process runs inside the iframes. One physical wheel gesture feeds both
   systems; each "corrects" the other; the pane alternates between two offsets
   at 30–60 Hz, which reads to the eye as flicker and duplicated elements. Full
   analysis: `.scratch/live-compare-mirroring/scroll-sync-diagnosis.md` in the
   workspace repo (root cause #1).

Fitting both dimensions makes the outer scroll containers stop existing, which
lets the outer sync be deleted outright. That kills half the flicker failure
class and is a hard prerequisite for the scroll-sync rework that follows. The
deletion is load-bearing, not cleanup.

## The decided approach (do not substitute another)

Panes always fit entirely on screen. Scale comes from available width; the
iframe's **viewport height** is derived from available height at that scale, so
the scaled pane fills its box exactly. Outer containers never scroll. Inner
scrolling (inside the iframes) is exclusively the mirror's job.

```
availWidth   = usable width for one pane's scaled region
availHeight  = usable height for one pane's scaled region
scale        = min(1, availWidth / presetWidth)
viewportH    = floor(availHeight / scale)     // the iframe's CSS height attr
wrapperW     = floor(presetWidth * scale)     // explicit box, transforms
wrapperH     = floor(viewportH  * scale)      // don't affect layout
```

The iframe is laid out at `presetWidth × viewportH` and visually shrunk with
`transform: scale(scale)` + `transform-origin: top left`. The wrapper around it
gets explicit `wrapperW × wrapperH` pixel dimensions plus `overflow: hidden`,
because a transform does not change the element's layout box — without an
explicitly sized wrapper the unscaled box creates phantom overflow and
scrollbars.

Both panes always receive the **same** derived viewport height, so the
comparison stays fair.

## Corrections to the source prompt

Apply these; they differ from `prompts/live-compare-auto-fit-layout.md` on
purpose:

1. **Use `Math.floor`, not `Math.round`, for the wrapper dimensions.** Rounding
   up can make the wrapper 0.5–1px larger than the space available, which
   reintroduces exactly the scrollbar this plan is meant to remove. Flooring can
   only ever leave a sub-pixel gap, which is invisible and harmless.
2. **Derive one shared viewport height from the smaller of the two panes'
   available heights** (`min(availHeightA, availHeightB)`), not from each pane
   independently. If the two panes' chrome differs by even a pixel — a status
   badge that wraps, a longer URL — independent derivation gives the two apps
   different viewport heights, which changes responsive breakpoints and makes
   the comparison lie.
3. **Round the scale to a stable value before writing it to state**
   (e.g. `Math.round(raw * 1000) / 1000`). ResizeObserver reports fractional
   sizes; unrounded scale churns state on sub-pixel noise and re-renders the
   iframe subtree, which is precisely what step 7 of the source prompt forbids.

## Current state — ASSUMPTIONS to verify in Step 0

Everything in this section is unverified. `A1`…`A8` are referenced by the STOP
conditions.

- **A1** — The component is at `app/live-compare/live-compare.tsx` and is a
  React client component styled with Tailwind.
- **A2** — It computes `scale = Math.min(1, containerWidth / targetWidth)` (or
  a close variant: width-only fit) and applies it via a CSS transform.
- **A3** — There is an outer scroll sync in that file: scroll listeners on the
  two pane elements plus a boolean guard held in a ref named `programmingRef`
  (or similar), used to suppress echo while one pane is scrolled
  programmatically.
- **A4** — The panes (or their scroll region) carry `overflow: auto` /
  `overflow-y: auto` (Tailwind: `overflow-auto`, `overflow-y-auto`).
- **A5** — There are two chrome components, `DesktopFrame` and `PhoneFrame`,
  wrapping each pane; `PhoneFrame` is selected when the preset width is
  ≤ 428px. This chrome is drawn at constant size and sits OUTSIDE the scaled
  region.
- **A6** — There are four viewport presets, one of which is "Desktop" at
  1440px and one of which is "Mobile" at ≤ 428px.
- **A7** — Each pane's iframe `src` is derived from the pane's selected
  worktree/port plus the current path, and there are existing hooks for URL
  sync, status, and mirroring that this plan must not reshape.
- **A8** — There is a "divergence panel" whose open/closed state changes the
  space available to the panes, and an app sidebar that is visible on the
  `/live-compare` route.

## Commands you will need

The target repo's toolchain is unknown to this plan. Discover it in Step 0 and
**fill this table in, in the plan file itself**, before Step 1:

| Purpose        | Command                        | Expected on success |
|----------------|--------------------------------|---------------------|
| Package manager| _fill in_ (`pnpm`/`npm`/`bun`) | —                   |
| Install        | _fill in_                      | exit 0              |
| Typecheck      | _fill in_                      | exit 0, no errors   |
| Lint           | _fill in_                      | exit 0              |
| Tests          | _fill in_                      | all pass            |
| Dev server     | _fill in_                      | serves the app      |

Discovery command:

```sh
cat package.json | sed -n '/"scripts"/,/}/p'
ls pnpm-lock.yaml package-lock.json bun.lock bun.lockb yarn.lock 2>/dev/null
```

The lockfile that exists determines the package manager. If several exist, use
the one referenced by the repo's CI config or `packageManager` field.

## Scope

**In scope**:

- `app/live-compare/live-compare.tsx` (or wherever Step 0 finds the component)
- A new hook file for the fit math, e.g. `app/live-compare/use-fit-scale.ts` —
  only if the component file is already large; inline it otherwise. Match
  whatever the repo already does for local hooks.
- The `DesktopFrame` / `PhoneFrame` chrome components — **only** if they must
  expose a ref or a measured chrome size for the arithmetic. No visual
  redesign.
- The app sidebar component, **only** for the auto-collapse behavior in Step 6.
- Tests for the fit math, if the repo has a unit-test runner (Step 0 tells you).

**Out of scope — do not touch even though they look related**:

- `mirror/inject.ts` and `mirror/launch.ts`. The inner scroll sync, the
  `__sauceSuppress` guard, the CDP path — all of it belongs to the follow-up
  task `prompts/live-compare-scroll-sync-rework.md`. Deleting the *outer* sync
  is in scope; touching the *inner* one is not.
- The overlay/blink/onion-skin layout modes from
  `prompts/dual-desktop-layout-modes.md`. This plan produces the baseline
  "Side by side" mode those build on. Do not add a mode switcher.
- The pane elements' existing plumbing: URL sync, status indicators, mirror
  hooks. Their shape stays as-is (assumption A7).
- The ≤ 428px PhoneFrame switching rule — unchanged.
- Any new runtime dependency. React + Tailwind only.

## Git workflow

- Branch: `advisor/001-live-compare-auto-fit` (or the repo's own convention if
  `git log --oneline -20` shows a clear one).
- Commit per step. Match the repo's observed commit-message style — check
  `git log --oneline -20` for conventional-commit prefixes (`feat:`, `fix:`)
  before writing the first message.
- Do not push and do not open a PR unless the operator asks.

---

## Steps

### Step 0: Verify the assumptions and record the ground truth

Do not edit anything in this step. Produce a short written record (paste it into
your final report) answering each item.

```sh
git rev-parse --short HEAD          # record: the plan had no target SHA
git log --oneline -20
ls app/live-compare/
grep -rn "Math.min(1" app/live-compare/
grep -rn "programmingRef\|scrollTop\|onScroll\|addEventListener('scroll'" app/live-compare/
grep -rn "overflow-auto\|overflow-y-auto\|overflow: *auto" app/live-compare/
grep -rn "DesktopFrame\|PhoneFrame" app/ components/ | head -30
grep -rn "428\|1440" app/live-compare/
```

Record, with `file:line` for each:

1. The component's real path and whether it is a client component (A1).
2. The exact current scale expression (A2).
3. Every piece of the outer scroll sync: listener registration sites, the guard
   ref's real name, and anything that reads or writes pane `scrollTop` /
   `scrollLeft` (A3).
4. Which elements carry `overflow: auto` in the pane subtree (A4).
5. How `DesktopFrame` / `PhoneFrame` are structured: what chrome they draw,
   whether the chrome is inside or outside the element that gets the transform,
   and how tall/wide that chrome is (A5). **This is the one measurement the fit
   math depends on most — get it exactly right.**
6. The four presets and their widths (A6).
7. How each iframe's `src` is computed, and which hooks touch the panes (A7).
8. How the divergence panel and the sidebar affect available space (A8).
9. Whether the iframe currently gets an explicit height, a `100%` height, or an
   aspect-ratio, and what its parent's height comes from.

**Verify**: you can answer all nine with `file:line` citations. If assumption
A2 or A3 is false — i.e. the fit is already two-dimensional, or there is no
outer scroll sync — **STOP and report**; the premise of this plan is gone.

### Step 1: Measure the available box with a ResizeObserver

Add measurement to the component (or the new hook). Requirements:

- Observe the **split container** — the element that holds both panes — not
  `window`. A `window.resize` listener misses the divergence panel opening, the
  sidebar collapsing, and toolbar changes; all three must trigger a re-fit.
- Also observe (or measure via refs) the constant chrome that `DesktopFrame` /
  `PhoneFrame` draw, so the arithmetic subtracts real numbers rather than
  hardcoded ones. Hardcoding chrome sizes breaks silently the next time someone
  restyles the frame.
- Coalesce observer callbacks into a **single `requestAnimationFrame`**: on
  each callback, cancel any pending frame and schedule one.
- **Never observe an element whose size this code sets.** Observe the container;
  size the wrapper. Observing the sized wrapper creates a feedback loop and the
  browser will log `ResizeObserver loop completed with undelivered
  notifications`.
- Write to state only when a value actually changed (compare against the
  previous scale / viewport height / wrapper dimensions). Combined with the
  scale rounding in "Corrections" #3, this stops sub-pixel jitter from
  re-rendering the iframe subtree.
- Clean up on unmount: `observer.disconnect()` and `cancelAnimationFrame`.

Per-pane available box:

```
availWidth  = (containerWidth - gap) / 2 - paneChromeWidth
availHeight = containerHeight - paneChromeHeight
```

where `paneChrome*` is the constant-size Desktop/Phone frame chrome plus any
per-pane toolbar, measured in this step.

**Verify**: `<typecheck command>` → exit 0. In the browser with the dev server
running, temporarily `console.log` the measured box, then toggle the divergence
panel: the log fires and the numbers change. Remove the log before committing.

### Step 2: Implement the fit math

Compute, in this order:

```ts
const scale = Math.round(Math.min(1, availWidth / presetWidth) * 1000) / 1000;
const viewportHeight = Math.floor(Math.min(availHeightA, availHeightB) / scale);
const wrapperWidth  = Math.floor(presetWidth * scale);
const wrapperHeight = Math.floor(viewportHeight * scale);
```

Both panes use the same `scale` and the same `viewportHeight`.

Apply:

- The iframe is laid out at `presetWidth × viewportHeight` — set both the CSS
  `width`/`height` and, if the repo already does so, the `width`/`height`
  attributes. Changing an iframe's size does **not** reload it (see
  "Constraints"), so this is safe.
- `transform: scale(scale)`, `transform-origin: top left` on the iframe.
- At `scale === 1` (Mobile preset on a wide window), center the pane
  horizontally within its box and letterbox the leftover space rather than
  stretching anything.

**Verify**: `<typecheck command>` → exit 0. In the browser at the Desktop
preset on a ~1500×850 window, the whole app is visible in both panes and the
scaled content reaches the bottom of the pane box.

### Step 3: Size the wrapper explicitly

The element directly wrapping each iframe gets:

- explicit `width: wrapperWidth + 'px'` and `height: wrapperHeight + 'px'`
- `overflow: hidden`
- `contain: layout paint`

Without the explicit dimensions the wrapper still occupies the *unscaled*
`presetWidth × viewportHeight` box and produces phantom overflow — the exact
scrollbars this plan removes.

**Verify**: in the browser DevTools, select the wrapper element and confirm its
computed `width`/`height` match the transformed content's visual size (within
1px), and that no ancestor shows a scrollbar.

### Step 4: Delete the outer scroll sync

Remove, from the component found in Step 0:

- the pane `scroll` event listeners (both registration and handler)
- the `programmingRef` guard (real name from Step 0) and every read/write of it
- every programmatic `scrollTop` / `scrollLeft` write on a pane element
- any pane-level `overflow: auto` / `overflow-y-auto` — panes become
  `overflow: hidden`

Do not touch anything under `mirror/` — the inner sync stays exactly as it is
until the follow-up task.

**Verify**:

```sh
grep -rn "programmingRef" app/                 # → no matches
grep -rn "scrollTop\|scrollLeft" app/live-compare/   # → no matches
grep -rn "overflow-auto\|overflow-y-auto" app/live-compare/  # → no matches
git status --short                             # → only in-scope files changed
git diff --stat -- mirror/                     # → empty
```

Then `<typecheck command>` and `<lint command>` → exit 0.

### Step 5: Add the scale readout

Show, once per pane or once for the pair (they always match):

```
1440 × 1012 @ 58%
```

— i.e. `presetWidth × viewportHeight @ round(scale * 100)%`. The numbers must
come from the same state that drives the transform, never from a second
calculation, so the badge can never disagree with what is on screen.

Below 60% scale, tint the badge amber and give it a tooltip suggesting a
stacked or overlay mode. **Do not implement those modes here** —
`prompts/dual-desktop-layout-modes.md` covers them; the tooltip is text only.

Use the repo's existing badge/tooltip components and Tailwind color tokens —
find one with `grep -rn "tooltip\|Badge" components/ | head -20` and match it.

**Verify**: at the Desktop preset on a ~1500×850 window the badge reads a value
under 60% and is amber; at the Mobile preset it reads `@ 100%` and is not
amber. The percentage matches the `transform: scale(...)` shown in DevTools.

### Step 6: Reclaim chrome

- Auto-collapse the app sidebar while the route is `/live-compare`, and restore
  the previous state on leaving the route **and** on unmount. Do not persist the
  collapse into the user's global preference — restore what was there before.
- Add a fullscreen toggle using the Fullscreen API
  (`element.requestFullscreen()` / `document.exitFullscreen()`), leaving only a
  slim toolbar. Handle the `fullscreenchange` event so the button state stays
  correct when the user presses Escape.

**Skip either item if the layout-modes work already landed it** — check with
`grep -rn "requestFullscreen\|fullscreen" app/` first, and say in your report
what you skipped and why.

**Verify**: navigating to `/live-compare` collapses the sidebar; navigating
away restores it to whatever it was. Fullscreen toggles both ways and the
panes re-fit (the ResizeObserver from Step 1 fires) with no iframe reload.

### Step 7: Rendering hygiene — guarantee the iframes never reload

This is the step most likely to be got wrong, and its failure mode (state loss)
is invisible until someone has typed into a form.

- The iframe JSX must have **stable identity**: a stable `key`, memoized props,
  and a `src` recomputed only when the pane's selected worktree or path
  genuinely changes. Wrap the `src` derivation in `useMemo` with an explicit
  dependency list; it must not include `scale`, `viewportHeight`, or any
  measured value.
- Scale and viewport values live in state (they change rarely, per Step 1's
  change-guard), but nothing on a per-scroll or per-resize-tick path may
  re-render the iframe subtree. Extract the iframe into a `React.memo`'d
  child if the parent re-renders for unrelated reasons.
- The sized wrapper keeps `contain: layout paint` from Step 3.

**Verify** (this is the acceptance test for the whole plan):

1. Start both worktree apps and open Live Compare at the Desktop preset.
2. Type text into a form field in **both** panes.
3. Resize the window, toggle the divergence panel, switch to fullscreen and
   back, and switch presets.
4. The typed text is still there in both panes. If any field cleared, an
   iframe reloaded → STOP and report which action caused it.

---

## Test plan

Step 0 tells you whether the repo has a unit-test runner and an E2E runner.

**Unit tests** (write these if a runner exists — the fit math is pure and worth
locking down). Extract the arithmetic into an exported pure function, e.g.
`computeFit({ availWidth, availHeightA, availHeightB, presetWidth })`, and test:

- Desktop preset (1440px) into a 700px-wide, 800px-tall available box →
  `scale ≈ 0.486`, `viewportHeight = floor(800 / 0.486)`, and
  `wrapperWidth ≤ 700`, `wrapperHeight ≤ 800` (the ≤ assertions are the ones
  that catch the round-vs-floor bug).
- Mobile preset (≤ 428px) into a wide box → `scale === 1`, `viewportHeight`
  equals the available height.
- Unequal pane heights → the shared `viewportHeight` derives from the smaller.
- All four presets × a 1000×700 box → `wrapperWidth ≤ availWidth` and
  `wrapperHeight ≤ availHeight` for every combination.

Model the test file's structure on an existing test in the repo — find one with
`ls **/*.test.ts*` and match its imports, naming, and assertion style.

**Manual matrix** (required regardless — run every cell):

| Window size | Preset  | Expect |
|-------------|---------|--------|
| 1500×850    | Desktop | both panes fully visible, badge amber, no scrollbars |
| 1500×850    | Mobile  | scale 100%, centered, letterboxed |
| 1000×700    | each of the four | no scrollbar anywhere on the page |
| any         | any, then toggle divergence panel | re-fits live, no reload |

Scrollbar check, pasted into the DevTools console on the Live Compare page —
it reports any element that can scroll:

```js
[...document.querySelectorAll('*')]
  .filter(el => el.scrollHeight > el.clientHeight + 1 ||
                el.scrollWidth  > el.clientWidth  + 1)
  .map(el => el.tagName + '.' + el.className)
```

Expected: an empty array (iframe *contents* are a separate document and do not
appear here — that is correct; inner scrolling is meant to work).

## Done criteria

All of these must hold:

- [ ] `<typecheck command>` exits 0
- [ ] `<lint command>` exits 0
- [ ] `<test command>` passes, including the new fit-math tests (if a runner
      exists; state explicitly in your report if none does)
- [ ] `grep -rn "programmingRef" app/` → no matches
- [ ] `grep -rn "scrollTop\|scrollLeft" app/live-compare/` → no matches
- [ ] `grep -rn "overflow-auto\|overflow-y-auto" app/live-compare/` → no matches
- [ ] `git diff --stat -- mirror/` → empty (the inner sync was not touched)
- [ ] `git status --short` → only files from the In-scope list are modified
- [ ] The console scrollbar check returns `[]` for every cell of the manual
      matrix
- [ ] Form state survives resize, divergence-panel toggle, fullscreen toggle,
      and preset switch in both panes (Step 7 verification)
- [ ] The scale badge's percentage equals the applied `transform: scale(...)`
- [ ] `plans/README.md` status row updated

## STOP conditions

Stop and report — do not improvise — if:

- **A2 or A3 is false** (no width-only fit, or no outer scroll sync). The plan's
  premise is gone; the code has moved on.
- **A5 is false in a specific way**: the Desktop/Phone chrome is *inside* the
  scaled region rather than outside it. The arithmetic in Step 1 assumes chrome
  is constant-size and outside; if it scales too, the fix is a different shape
  and needs a decision, not a guess.
- The iframe's `src` turns out to depend on layout values (A7 false). Breaking
  that dependency may require touching the mirror plumbing, which is out of
  scope.
- Any action in the Step 7 verification reloads an iframe and you cannot find
  the cause within one focused attempt. Report which action, and what changed
  in the React tree.
- A step's verification fails twice after a reasonable fix attempt.
- The fix appears to require editing anything under `mirror/`.
- The repo has no typecheck and no test command at all — report that first; a
  verification baseline may need to land before this change.

## Constraints (repeat of the non-negotiables)

- **Never reparent, re-key, or re-append an iframe.** That reloads it and loses
  app state. Changing an iframe's CSS size, transform, or `width`/`height`
  attributes does **not** reload it; changing `src`, `key`, or its position in
  the DOM tree does. All fitting is CSS on stable elements.
- Works for all four presets with both `DesktopFrame` and `PhoneFrame`; the
  ≤ 428px PhoneFrame switch is unchanged.
- React + Tailwind, no new runtime dependencies.
- This becomes the baseline "Side by side" mode for the layout-modes task —
  keep the pane elements and their plumbing (URL/status/mirror hooks) untouched
  in shape.

## Maintenance notes

For whoever owns this next:

- **The immediate follow-up is the scroll-sync rework**
  (`prompts/live-compare-scroll-sync-rework.md`). It assumes the outer sync is
  gone and that the only scrolling left is inside the iframes. If a future
  change reintroduces an outer scroll container, that rework's echo-prevention
  design breaks.
- **The layout-modes work** (`prompts/dual-desktop-layout-modes.md`) builds
  overlay/blink/stacked modes on top of these same two iframe elements. Its
  hard constraint is identical: modes are pure CSS on a stable DOM, never
  re-appending nodes. The `computeFit` function should be reusable by the
  stacked mode with different `availWidth` / `availHeight` inputs — keep it
  pure and preset-agnostic.
- **What a reviewer should scrutinize**: (a) that no code path puts a measured
  value into the iframe's `src`, `key`, or parent chain; (b) `Math.floor` on the
  wrapper dimensions, not `round` — a reviewer "fixing" this to `round`
  reintroduces the 1px scrollbar; (c) that the ResizeObserver observes the
  container and not an element this code sizes.
- **Deferred on purpose**: crisper downscaling via CSS `zoom` instead of
  `transform: scale()` (noted in
  `.scratch/live-compare-dual-desktop/brainstorm.md`, idea 3) — worth trying
  later, but it changes layout participation and would muddy this change.
