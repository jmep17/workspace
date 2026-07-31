# Frontend look-and-tooling overhaul: catppuccin, Maple Mono, and six plugins

Gruvbox was the default from the greenfield build onward, with catppuccin and
tokyonight installed but unused. The switch to catppuccin-mocha is partly
taste, but the deciding argument is coverage: catppuccin is the only scheme
here that ships hand-written highlight groups for every plugin in this config
— blink, snacks, noice, trouble, render-markdown, octo, neotest, dap. The
others fall back on generic groups, which leaves plugin UI approximately
right rather than deliberately styled. Verified by asserting the integration
groups exist after load (`BlinkCmpMenu`, `SnacksDashboardHeader`,
`NoiceCmdline`, `TroubleNormal`, `RenderMarkdownH1Bg`, `TreesitterContext`,
`WhichKeyNormal` are all defined; `Normal` resolves to mocha's `#1e1e2e`).
Integrations are listed explicitly rather than via `auto_integrations = true`
— the plugin set is known and a written list is greppable when one is added
or cut. gruvbox stays installed so the old look is one `<leader>uC` away, and
`lua/config/theme.lua` already persists whatever gets chosen.

The theme is not just nvim's. tmux, Ghostty, and fish all carried gruvbox
literals, and two of them said "matching nvim" in their own comments, so the
palette moved in all four. Leaving them would have made those comments lies
and the stack visibly mismatched.

Fonts moved from JetBrains Mono to Maple Mono NF. It bakes Nerd Font glyphs
into the family, so one font covers text and icons with no fallback juggling,
and it ships a true cursive italic — which is what makes catppuccin's italic
comments read as a different voice rather than just slanted code. JetBrains
Mono stays as the second `font-family` entry: Ghostty treats repeats as a
fallback chain, so a machine without Maple installed still renders every
glyph. `font-thicken`, a 12% cell-height bump, and a 0.96 background opacity
with blur are the rest of the terminal polish; `minimum-contrast = 1.05`
guards the opacity from ever making output unreadable.

Six plugins were added, each closing a gap that was being worked around
outside the editor:

- **tailwind-tools** — class colours and conceal. It overlaps
  nvim-highlight-colors on Tailwind classes, and wins the overlap because it
  asks tailwindcss-language-server for the colour, so a customised palette
  (any real project) renders correctly; the other plugin matches class names
  against a static table of stock Tailwind colours and would render a
  confidently wrong swatch. `enable_tailwind` is therefore now off in
  `css.lua`. `server.override = false` because `lsp.lua` stays the single
  owner of server config — the default `true` registers tailwindcss twice.
- **package-info** — latest versions inline in package.json, replacing an
  `npm outdated` round trip. Buffer-local keymaps: `<leader>p…` means nothing
  in a .tsx buffer, so it does not get to hold that prefix globally.
- **kulala** — `.http` files as a REST client. The point over a GUI client is
  that requests live in the repo beside the code that calls them, so they
  diff, review, and branch with it. No `cmd` trigger in its spec: it registers
  no user commands at all, which cost a wrong `cmd = { "Kulala" }` entry
  before it was caught.
- **render-markdown** — this repo is markdown (specs, ADRs, CLAUDE.md), and
  so is everything Claude answers with.
- **trouble + todo-comments** — a persistent list to work through, which is a
  different job from the snacks pickers already on `<leader>s`: a picker is
  modal and closes on pick. The diagnostics picker stays.
- **grug-far** — project-wide find *and* replace. `:%s` is one file and the
  grep picker finds without changing; a rename spanning a component, its
  stories, and its tests needs both halves at once.

Plus treesitter-context (sticky scope header — JSX nests deep enough that
"which component am I in" is a real question), and vtsls source-action
keymaps for organize/add-missing/remove-unused/fix-all, bound only where
vtsls is attached.

snacks' dashboard, scroll, zen, and image modules were previously off as "eye
candy we opted out of" (ADR 0003). The overhaul turns them on: the request was
explicitly for a better-looking editor, and all four are inert until you open
a blank nvim, scroll, or put an image on screen. Images are the one with a
real dependency chain — they draw with the Kitty graphics protocol, which
Ghostty speaks, but tmux swallows it without `allow-passthrough on`, so that
line went into `tmux.conf` alongside `update-environment` for TERM. ImageMagick
is required on PATH.

Everything above was verified by loading the config in Neovim 0.12.4 with a
real UI attached, asserting plugin load state, highlight groups, keymap
registration, and lazy-load triggers. Three bugs were caught that way and
fixed: a nonexistent `jsonc` treesitter parser, `TSContextToggle` (the command
is `TSContext toggle`), and kulala's navigation functions living on the
top-level module rather than `kulala.ui` as its README documents. Not
verifiable in that sandbox, and left to first launch on the Mac: treesitter
parser compilation and Mason server installation (both blocked by the
network proxy there), and anything font- or terminal-rendering related.
