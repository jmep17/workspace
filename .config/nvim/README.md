# nvim

Hand-rolled Neovim config for full-stack work (TypeScript/React + Python).
Built greenfield for ownership — every plugin here was a deliberate choice
(decision records live in [`../../docs/adr/`](../../docs/adr/)).

## Requirements

- Neovim ≥ 0.12 (nvim-treesitter's `main` branch requires it)
- `git`, a C compiler, `tree-sitter` CLI ≥ 0.26.1, `curl`/`tar`/`unzip`
- `node` (fnm), `python3` — Mason skips every package whose runtime is absent
- `rg`, `fzf`, `lazygit`, `gh` (authenticated), the `claude` CLI
- `css-variables-language-server`, installed globally with pnpm/npm
- A Nerd Font

Per-package-manager install commands for all of the above — Homebrew,
MacPorts, apt, dnf, pacman, zypper, apk, Nix, winget, Scoop, Chocolatey — are
in [`TOOLCHAIN.md`](TOOLCHAIN.md), along with what Mason does and doesn't
handle.

## Bootstrap

This is the active config: `~/.config/nvim -> ~/src/workspace/.config/nvim` (cutover
2026-07-16). On a fresh machine:

```fish
ln -s ~/src/workspace/.config/nvim ~/.config/nvim
```

First launch installs plugins (lazy.nvim), then LSP servers/formatters/
debuggers (Mason — watch `:Mason` for progress). Treesitter parsers compile
via `:TSUpdate` during install.

Install the toolchain *first*: Mason silently skips any package whose runtime
is missing, so a machine without `node` ends up with Python and Lua support
and nothing else. See [`TOOLCHAIN.md`](TOOLCHAIN.md).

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
  completion.lua         blink.cmp (pinned v1)
  treesitter.lua         nvim-treesitter main branch + autotag + commentstring
  formatting.lua         conform: prettier/ruff/stylua, format-on-save + toggles
  linting.lua            nvim-lint: shellcheck/hadolint/markdownlint
  testing.lua            neotest: pytest/vitest/jest
  dap.lua                nvim-dap + dap-ui: debugpy, js-debug
  snacks.lua             picker, notifier, indent, lazygit, + toggles
  oil.lua                file explorer (directory-as-buffer)
  git.lua                gitsigns, diffview, mini.diff
  octo.lua               octo.nvim: GitHub PRs/issues (<leader>gp…, needs gh CLI)
  ui.lua                 lualine, which-key
  editor.lua             mini.surround, mini.pairs, leap
  ai.lua                 claudecode.nvim (no Copilot — deliberate)
  colorscheme.lua        gruvbox (default), catppuccin, tokyonight
```

## CSS modules and colours

See [ADR 0007](../../docs/adr/0007-css-modules-navigation-and-inline-colours.md)
for why these pieces were chosen.

- `gd` on `styles.foo` in a JS/TS buffer jumps to the `.foo` rule in the
  imported `*.module.css` (cssmodules_ls). It jumps straight there rather than
  offering a picker — vtsls answers the same position with the project's
  `*.module.css` type shim, which is never the thing you wanted. `gd`
  everywhere else is unchanged.
- If the build camelCases kebab-case classnames (`.btn--lg` written as
  `styles.btnLg`), add `init_options = { camelCase = "dashes" }` to the
  `cssmodules_ls` block in `lsp.lua` so lookups match.
- Colour values show an inline swatch: hex, `rgb()`, `hsl()`, named colours,
  Tailwind classes, and `var(--token)` usages resolved to the declared value.
  `<leader>uc` toggles them.
- That variable resolution only scans the current buffer. A token declared in
  another file (a shared `tokens.css`) gets no swatch — use `gd` to jump to the
  declaration or `K` to read its value, both answered project-wide by
  css_variables.

## Conventions

- Keymaps mirror LazyVim mnemonics (`<leader>ff`, `<leader>gg`, `]h`, `<leader>ca`, …)
- Format-on-save is on; `<leader>uf` toggles it, `:FormatDisable[!]` for buffer/global
- Swap-friendly server slots: vtsls → tsgo, basedpyright → pyrefly are one-line changes in `lsp.lua`
