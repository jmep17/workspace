# nvim

Hand-rolled Neovim config for full-stack work (TypeScript/React + Python).
Built greenfield for ownership — every plugin here was a deliberate choice
(decision records live in [`../../docs/adr/`](../../docs/adr/)).

## Requirements

- Neovim ≥ 0.11 (built against 0.12; kulala needs 0.12)
- `git`, `node` (fnm), `python3`, `rg`, `fzf`, `lazygit`
- A Nerd Font — Maple Mono NF by default (`.config/ghostty/config`)
- `imagemagick` for inline images (`brew install imagemagick`)
- Optional: `npm i -g neovim` + `:UpdateRemotePlugins` for `:TailwindSort`

## Bootstrap

This is the active config: `~/.config/nvim -> ~/src/workspace/.config/nvim` (cutover
2026-07-16). On a fresh machine:

```fish
ln -s ~/src/workspace/.config/nvim ~/.config/nvim
```

First launch installs plugins (lazy.nvim), then LSP servers/formatters/
debuggers (Mason — watch `:Mason` for progress). Treesitter parsers compile
via `:TSUpdate` during install.

The retired LazyVim setup is preserved: config at
`~/.config/nvim-lazyvim-backup`, data/state/cache under the same
`-lazyvim-backup` suffix in `~/.local/share`, `~/.local/state`, `~/.cache`.
To roll back, delete the `~/.config/nvim` symlink and move those four
directories back to their original names.

## Layout

```
init.lua                 entry: options → lazy → theme → keymaps → autocmds
lua/config/
  options.lua            vim options, leaders, vim.g.autoformat default
  lazy.lua               lazy.nvim bootstrap
  theme.lua              colorscheme persistence (state file)
  keymaps.lua            plugin-independent keymaps
  autocmds.lua           QoL autocommands
lua/plugins/             one file per concern; lazy.nvim imports the dir
  lsp.lua                Mason + vtsls/basedpyright/ruff/eslint + LspAttach keymaps
  css.lua                nvim-highlight-colors: inline colour swatches
  tailwind.lua           tailwind-tools: class colours, conceal, sorting
  npm.lua                package-info: dependency versions in package.json
  http.lua               kulala: REST client for .http files
  markdown.lua           render-markdown: in-buffer markdown rendering
  completion.lua         blink.cmp (pinned v1)
  treesitter.lua         nvim-treesitter main branch + autotag + context + commentstring
  formatting.lua         conform: prettier/ruff/stylua, format-on-save + toggles
  linting.lua            nvim-lint: shellcheck/hadolint/markdownlint
  testing.lua            neotest: pytest/vitest/jest
  dap.lua                nvim-dap + dap-ui: debugpy, js-debug
  snacks.lua             picker, explorer, dashboard, image, zen, + toggles
  git.lua                gitsigns, diffview, mini.diff
  octo.lua               octo.nvim: GitHub PRs/issues (<leader>gp…, needs gh CLI)
  lists.lua              trouble + todo-comments (the <leader>x group)
  ui.lua                 lualine, which-key
  editor.lua             mini.surround, mini.pairs, grug-far, leap
  ai.lua                 claudecode.nvim (no Copilot — deliberate)
  colorscheme.lua        catppuccin (default), tokyonight, rose-pine, kanagawa, gruvbox
```

## Look

catppuccin-mocha is the default (ADR 0008). `<leader>uC` switches, and the
choice persists across restarts via `lua/config/theme.lua` — gruvbox is still
installed, so the previous look is one switch away.

The terminal stack matches: `.config/ghostty/config` (Catppuccin Mocha/Latte
following the OS light–dark switch, Maple Mono NF), `.config/tmux/tmux.conf`
(status line), and `.config/fish/config.fish` (shell colours). Changing the
nvim theme alone will leave the other three behind.

Frontend-facing eye candy that is on by default: a dashboard on empty start,
smooth scrolling, animated indent guides, sticky treesitter context, and
inline images. `<leader>u` fronts the toggles for all of it.

## CSS, Tailwind, and colours

See [ADR 0007](../../docs/adr/0007-css-modules-navigation-and-inline-colours.md)
and [ADR 0008](../../docs/adr/0008-frontend-look-and-tooling-overhaul.md).

- `gd` on `styles.foo` in a JS/TS buffer jumps to the `.foo` rule in the
  imported `*.module.css` (cssmodules_ls). It jumps straight there rather than
  offering a picker — vtsls answers the same position with the project's
  `*.module.css` type shim, which is never the thing you wanted. `gd`
  everywhere else is unchanged.
- If the build camelCases kebab-case classnames (`.btn--lg` written as
  `styles.btnLg`), add `init_options = { camelCase = "dashes" }` to the
  `cssmodules_ls` block in `lsp.lua` so lookups match.
- Colour values show an inline swatch: hex, `rgb()`, `hsl()`, named colours,
  and `var(--token)` usages resolved to the declared value. `<leader>uc`
  toggles them.
- That variable resolution only scans the current buffer. A token declared in
  another file (a shared `tokens.css`) gets no swatch — use `gd` to jump to the
  declaration or `K` to read its value, both answered project-wide by
  css_variables.
- **Tailwind classes are handled by tailwind-tools, not nvim-highlight-colors**
  (`enable_tailwind = false` there, deliberately). It reads colours from
  tailwindcss-language-server, so they reflect the project's own
  `tailwind.config` theme rather than stock Tailwind values. Long class
  attributes conceal to a single symbol — `<leader>uT` toggles that,
  `<leader>ut` the colour hints.

## Keymap additions

| Key | Does |
| --- | --- |
| `<leader>co` / `cM` / `cu` / `cA` | TS: organize imports / add missing / remove unused / fix all (vtsls buffers only) |
| `<leader>cs` | Sort Tailwind classes (needs the node remote-plugin host) |
| `<leader>xx` / `xX` | Trouble diagnostics: project / buffer |
| `<leader>xt` | Todo list |
| `<leader>sR` | Project-wide find & replace (grug-far) |
| `<leader>R…` | REST requests in `.http` files (kulala); `<leader>Rb` scratchpad |
| `<leader>p…` | package.json dependency actions (buffer-local) |
| `<leader>uz` / `uZ` | Zen mode / zoom |
| `<leader>ui` | Hover the image under the cursor |
| `<leader>uk` / `um` | Toggle treesitter context / markdown rendering |

## Conventions

- Keymaps mirror LazyVim mnemonics (`<leader>ff`, `<leader>gg`, `]h`, `<leader>ca`, …)
- Format-on-save is on; `<leader>uf` toggles it, `:FormatDisable[!]` for buffer/global
- Swap-friendly server slots: vtsls → tsgo, basedpyright → pyrefly are one-line changes in `lsp.lua`
