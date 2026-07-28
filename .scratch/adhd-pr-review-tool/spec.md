# Spec: focus-review — ADHD-friendly pull request review

Status: prototype built (`bin/focus-review`)

## Problem

PR review is hostile to ADHD brains in specific, nameable ways:

1. **The wall of diff.** GitHub presents the whole PR at once. Everything
   competes for attention; nothing says "start here".
2. **No externalized working memory.** Half-formed concerns ("wait, does
   this handle empty input?") must be held in your head while you keep
   reading, or you context-switch to the comment box and lose the thread.
3. **Interruption is fatal.** Step away mid-review and there is no record
   of where you were, what you'd already judged, or what you meant to
   come back to. Restarting from scratch is so aversive that reviews rot.
4. **The browser is a distraction machine.** The review lives one tab
   away from everything else.

## Design principles

- **One chunk at a time.** The unit of review is a file (or a single hunk
  for big files), never the whole PR. The screen shows exactly one chunk.
- **Small wins first.** Chunks are ordered smallest-first by default so
  momentum builds before the hard files arrive.
- **Every keystroke is externalized memory.** Notes and flags are captured
  inline, one line of typing, without leaving the chunk. Nothing has to be
  held in the head.
- **Interruption is a first-class feature, not a failure.** State is saved
  after every chunk. `focus-review` with no args resumes with a recap:
  where you were, what's done, what you last said.
- **Stays in the terminal.** Pure git — works with `gh pr checkout`, plain
  branches, any host, offline.
- **The output is a deliverable.** `focus-review notes` compiles your
  notes and flags into paste-ready markdown for the actual PR review.

## CLI surface

```
focus-review start [BASE] [--order size|large|path|risk] [--split N]
                   [--summaries] [--no-clear]
focus-review            # resume (default when a session exists)
focus-review status     # progress bar + where you left off, no side effects
focus-review notes      # compile notes/flags to markdown (stdout)
focus-review reset      # discard the session
```

Per-chunk keys: `Enter` looks good · `n` note · `f` flag for second look ·
`s` push to end of queue · `o` open file in $EDITOR · `b`/`q` save & take a
break.

## Mechanics

- Diff source: `git diff BASE...HEAD` (merge-base semantics). BASE defaults
  to `origin/HEAD`, falling back to `origin/main`/`main`.
- Chunking: one chunk per file; files over `--split` changed lines
  (default 80) become one chunk per hunk.
- State: JSON at `$GIT_DIR/focus-review.json` in the reviewed repo —
  survives anything short of deleting the clone, never committed.
- Patch text is stored in the session, so resume renders identically even
  if the branch has moved (a moved HEAD triggers a warning).
- Skipped chunks recycle to the end of the queue; flagged chunks are
  offered as a second pass once everything else is done.
- Gentle break nudge after 20 minutes of continuous review; total focus
  time accumulates across sittings.

## Non-goals (prototype)

- Posting reviews to GitHub (compile with `notes`, paste or `gh pr review`).
- Syntax highlighting, side-by-side view, TUI framework — plain ANSI keeps
  it dependency-free.
- Multiple concurrent sessions per repo (one PR at a time is the point).

## Extensions (implemented)

- `--order risk`: path keywords (auth, migration, crypto, concurrency, …)
  plus risky tokens in added lines score each chunk; riskiest first,
  tests/docs/lockfiles last. Chunks scoring ≥3 get a `⚠ risky` badge in
  every ordering.
- `--summaries`: an LLM pre-pass writes a one-sentence plain-words
  description under each chunk title, cutting re-orientation cost after a
  break. Lazily generated per chunk, cached in the session, `claude -p` by
  default — override with `FOCUS_REVIEW_SUMMARIZER` (reads prompt on
  stdin, prints one line). Missing summarizer degrades to no summaries.

## Future ideas

- `focus-review post` via `gh api` to file the compiled notes as a draft
  review.
