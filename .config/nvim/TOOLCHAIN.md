# Toolchain

Every external program this config needs, and how to install it with each
package manager. Nothing here is optional-by-taste — each entry maps to a
feature that silently does nothing when the binary is absent.

Version data verified 2026-08-05 (sources at the bottom). Distro versions
drift; the **Gotchas** section lists the ones that are currently too old.

## What Mason installs vs. what you install

[Mason](https://github.com/mason-org/mason.nvim) downloads the language
servers, formatters, linters, and debug adapters listed in
[`lua/plugins/lsp.lua`](lua/plugins/lsp.lua) on first launch. It does **not**
install the runtimes those packages are built on. Missing runtime → Mason
skips the package with an error you have to open `:Mason` to see.

| Layer | Who installs it |
|---|---|
| Runtimes (`node`, `python3`, a C compiler) | **You** — see [Core dependencies](#core-dependencies) |
| LSPs, formatters, linters, DAP adapters | Mason, automatically |
| `css-variables-language-server` | **You** — see [Manual npm install](#manual-npm-install) |
| Editor-adjacent binaries (`lazygit`, `gh`, `rg`, `claude`) | **You** |
| Project tools (`prettier`, `eslint`, `pytest`, `vitest`) | Per project — see [Per-project tools](#per-project-tools) |

## Core dependencies

| Binary | Needed for | Breaks if missing |
|---|---|---|
| `nvim` ≥ 0.12 | Everything | — |
| `git` | lazy.nvim, Mason, gitsigns, diffview | Nothing loads |
| `cc` (C compiler) | Treesitter parser compilation | No syntax highlighting |
| `tree-sitter` CLI ≥ 0.26.1 | nvim-treesitter `main` branch | Parsers never install |
| `curl`, `tar`, `unzip`, `gzip` | Mason + treesitter downloads | Most packages fail |
| `node` + `npm` | Mason's npm-backed packages (13 of them) | vtsls, eslint, jsonls, yamlls, dockerls, html, cssls, cssmodules_ls, tailwindcss, emmet, prettier, markdownlint, js-debug all missing |
| `python3` + `venv`/`pip` | Mason's PyPI packages | basedpyright, ruff, debugpy missing |
| `rg` (ripgrep) | `Snacks.picker.grep` (`<leader>/`, `<leader>sg`) | Grep pickers return nothing |
| `fzf` | Shell fuzzy-finding (not required by snacks) | — |
| `lazygit` | `<leader>gg`, `<leader>gl` | Keymap errors |
| `gh`, authenticated | octo.nvim PR review (`<leader>gp…`) | `:Octo` errors |
| `claude` CLI | claudecode.nvim (`<leader>ac`) | Terminal opens empty |
| A Nerd Font | Icons in lualine, pickers, diagnostics | Tofu boxes |

`fnm` is how this config expects `node` to be managed
([`.config/fish/config.fish:20-21`](../fish/config.fish)) — it switches
versions per project from `.node-version`/`.nvmrc`. Any node manager works;
`node` just has to be on `PATH` when nvim starts.

---

## Homebrew (macOS, Linux)

```sh
brew install neovim git tree-sitter ripgrep fzf lazygit gh fnm
brew install --cask font-jetbrains-mono-nerd-font   # macOS
fnm install --lts                                    # provides node + npm
xcode-select --install                               # C compiler (macOS)
```

`python3` ships with macOS. `curl`, `tar`, `unzip`, `gzip` are preinstalled.

On Linux, Homebrew fonts need `--cask` too, or install the font manually
(see [Nerd Font on Linux](#nerd-font-on-linux)).

## MacPorts (macOS)

```sh
sudo port selfupdate
sudo port install neovim git tree-sitter ripgrep fzf lazygit gh fnm nodejs24 python313
xcode-select --install
```

MacPorts versions node and python packages by number — pick the current ones
with `port search nodejs` / `port search python3`.

## apt (Debian 13+, Ubuntu)

```sh
sudo apt update && sudo apt install -y \
    git build-essential curl tar unzip gzip \
    ripgrep fzf python3 python3-venv python3-pip
```

Then the four that apt can't supply at a usable version:

```sh
# Neovim — apt ships 0.9–0.10, this config needs ≥0.12
sudo add-apt-repository ppa:neovim-ppa/unstable && sudo apt install neovim

# tree-sitter CLI — apt ships 0.20–0.22, needs ≥0.26.1
cargo install tree-sitter-cli

# node — via fnm (not packaged for apt)
curl -fsSL https://fnm.vercel.app/install | bash && fnm install --lts

# gh — apt's copy is years behind
(type -p wget >/dev/null || sudo apt install wget -y) \
  && sudo mkdir -p -m 755 /etc/apt/keyrings \
  && wget -nvO- https://cli.github.com/packages/githubcli-archive-keyring.gpg \
     | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null \
  && sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
  && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
     | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
  && sudo apt update && sudo apt install gh -y
```

`lazygit` is in Debian 13 and Ubuntu 25.04+ (`sudo apt install lazygit`). On
older releases use the [binary
install](https://github.com/jesseduffield/lazygit#ubuntu).

## dnf (Fedora, RHEL)

```sh
sudo dnf install -y \
    git gcc gcc-c++ make curl tar unzip gzip \
    neovim ripgrep fzf tree-sitter-cli nodejs npm python3 python3-pip
```

Two need extra repos:

```sh
# lazygit — not in the Fedora repos
sudo dnf copr enable dejan/lazygit && sudo dnf install lazygit

# gh — official repo keeps it current
sudo dnf install dnf5-plugins
sudo dnf config-manager addrepo --from-repofile=https://cli.github.com/packages/rpm/gh-cli.repo
sudo dnf install gh
```

On Fedora 42, `neovim` is 0.10 — too old. Use
[`dnf copr enable agriffis/neovim-nightly`](https://copr.fedorainfracloud.org/coprs/agriffis/neovim-nightly/)
or the official AppImage. Fedora 43+ is fine.

## pacman (Arch)

Best-covered distro — everything is in the official repos at current versions.

```sh
sudo pacman -S --needed \
    base-devel git curl tar unzip gzip \
    neovim tree-sitter-cli ripgrep fzf lazygit github-cli fnm \
    nodejs npm python python-pip \
    ttf-jetbrains-mono-nerd
```

## zypper (openSUSE)

```sh
sudo zypper install -t pattern devel_basis
sudo zypper install -y \
    git curl tar unzip gzip neovim ripgrep fzf nodejs24 npm24 python313 python313-pip
```

```sh
# lazygit — via the Go devel repo
sudo zypper ar https://download.opensuse.org/repositories/devel:/languages:/go/openSUSE_Factory/devel:languages:go.repo
sudo zypper ref && sudo zypper in lazygit

# gh — official repo
sudo zypper addrepo https://cli.github.com/packages/rpm/gh-cli.repo
sudo zypper ref && sudo zypper install gh

# tree-sitter CLI
cargo install tree-sitter-cli
```

## apk (Alpine)

```sh
apk add build-base git curl tar unzip gzip \
    ripgrep fzf github-cli nodejs npm python3 py3-pip
```

Alpine's `neovim` (0.10), `tree-sitter` (0.22), and `lazygit` (0.44) are all
too old on 3.21. Use `edge` repos, or:

```sh
cargo install tree-sitter-cli
# neovim + lazygit: download the release tarballs from GitHub
```

## Nix

```sh
nix profile install \
    nixpkgs#neovim nixpkgs#git nixpkgs#tree-sitter nixpkgs#ripgrep \
    nixpkgs#fzf nixpkgs#lazygit nixpkgs#gh nixpkgs#fnm \
    nixpkgs#nodejs nixpkgs#python3 nixpkgs#gcc \
    nixpkgs#nerd-fonts.jetbrains-mono
```

Or in a `home.nix` / `configuration.nix`, add the same attribute names to
`home.packages` / `environment.systemPackages`.

## winget (Windows)

```powershell
winget install Neovim.Neovim Git.Git BurntSushi.ripgrep.MSVC junegunn.fzf `
               JesseDuffield.lazygit GitHub.cli Schniz.fnm `
               OpenJS.NodeJS.LTS Python.Python.3 Rustlang.Rustup
cargo install tree-sitter-cli
```

A C compiler comes from Visual Studio Build Tools
(`winget install Microsoft.VisualStudio.2022.BuildTools`) with the
"Desktop development with C++" workload.

## Scoop (Windows)

```powershell
scoop bucket add main; scoop bucket add extras; scoop bucket add nerd-fonts
scoop install neovim git tree-sitter ripgrep fzf lazygit gh fnm nodejs-lts python
scoop install JetBrainsMono-NF
```

## Chocolatey (Windows)

```powershell
choco install neovim git tree-sitter ripgrep fzf lazygit gh fnm nodejs-lts python3
choco install nerd-fonts-jetbrainsmono
```

---

## Manual npm install

`css_variables` is the one language server Mason does **not** manage. It's
enabled by hand in [`lua/plugins/lsp.lua:125`](lua/plugins/lsp.lua) and
resolved from `PATH`, so it has to be a global install:

```sh
pnpm add -g css-variables-language-server   # or:
npm  install -g css-variables-language-server
yarn global add css-variables-language-server
bun  add -g css-variables-language-server
```

Without it, cross-file `var(--token)` goto-definition and hover in CSS
buffers silently do nothing. Everything else in the CSS stack still works.

## Claude Code CLI

claudecode.nvim embeds the real CLI rather than reimplementing it:

```sh
npm install -g @anthropic-ai/claude-code   # or: curl -fsSL https://claude.ai/install.sh | bash
```

## Nerd Font on Linux

No package manager covers this consistently. Manual install always works:

```sh
mkdir -p ~/.local/share/fonts
curl -fLO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz
tar -xf JetBrainsMono.tar.xz -C ~/.local/share/fonts
fc-cache -fv
```

Arch has it packaged as `ttf-jetbrains-mono-nerd`; Nix as
`nerd-fonts.jetbrains-mono`.

---

## Per-project tools

These are **not** global installs. The config resolves them from the project
you're editing, so each repo needs its own:

| Tool | Resolution | Config |
|---|---|---|
| `prettier` | project `node_modules` first, Mason's copy as fallback | [`formatting.lua:39-47`](lua/plugins/formatting.lua) |
| `eslint` | the eslint LSP needs the project's own eslint + config | [`lsp.lua:99`](lua/plugins/lsp.lua) |
| `pytest` | the project's Python environment | [`testing.lua:16`](lua/plugins/testing.lua) |
| `vitest` / `jest` | project `node_modules`; each adapter detects its own config files | [`testing.lua:17-18`](lua/plugins/testing.lua) |

A repo with no eslint installed just gets no eslint diagnostics — that's
expected, not a broken setup.

---

## Gotchas

**Neovim is too old in most distro repos.** This config needs ≥0.12 (the
nvim-treesitter `main` branch requirement). As of 2026-08-05: Ubuntu 24.04
ships 0.9.5, Ubuntu 25.10 and Debian 13 ship 0.10.4, Fedora 42 ships 0.10.4,
Alpine 3.21 ships 0.10.4. Arch, Homebrew, MacPorts, Nix, Scoop, and
Chocolatey all ship 0.12.x.

**The tree-sitter CLI must not come from npm.** nvim-treesitter's `main`
branch requires ≥0.26.1 "installed via your package manager, **not npm**".
Debian 13 ships 0.22.6, Ubuntu 25.10 ships 0.22.6, Alpine 3.21 ships 0.22.2 —
all unusable. `cargo install tree-sitter-cli` is the reliable fallback.

**No node means half the toolchain is missing, quietly.** 13 of the Mason
packages are npm-backed. With no `node` on `PATH`, Mason installs only
`basedpyright`, `ruff`, `lua-language-server`, and `marksman` — you get Python
and Lua support and nothing else, with no error unless you open `:Mason`.

**`gh` is named differently on Arch and Alpine** (`github-cli`), and the
distro-packaged copies on Debian/Ubuntu/Fedora lag the official repo by a
year or more.

**`lazygit` isn't in the Fedora repos at all** (COPR only) and isn't in
Ubuntu before 25.04.

**`fnm` isn't packaged for apt, dnf, or apk** — use the install script.

## Verifying

```vim
:checkhealth        " runtime/provider problems
:Mason              " per-package install status; failures show here
:ConformInfo        " which formatter resolved for this buffer
:LspInfo            " which servers attached
:TSInstallInfo      " parser install status
```

A quick shell check of the pieces Mason can't tell you about:

```fish
for c in nvim git cc tree-sitter node npm python3 rg lazygit gh \
         css-variables-language-server claude
    command -v $c > /dev/null; or echo "MISSING: $c"
end
```

## Sources

- Neovim per-manager commands — [neovim/neovim INSTALL.md](https://github.com/neovim/neovim/blob/master/INSTALL.md)
- nvim-treesitter `main` requirements — [nvim-treesitter README](https://github.com/nvim-treesitter/nvim-treesitter/blob/main/README.md)
- lazygit per-manager commands — [jesseduffield/lazygit README](https://github.com/jesseduffield/lazygit#installation)
- `gh` per-manager commands — [cli/cli install_linux.md](https://github.com/cli/cli/blob/trunk/docs/install_linux.md)
- fnm install methods — [Schniz/fnm README](https://github.com/Schniz/fnm#installation)
- Nerd Font install — [ryanoasis/nerd-fonts README](https://github.com/ryanoasis/nerd-fonts#font-installation)
- Cross-distro package names and versions — [Repology](https://repology.org/)
- `css-variables-language-server` — [npm](https://www.npmjs.com/package/css-variables-language-server)
- `tree-sitter-cli` — [crates.io](https://crates.io/crates/tree-sitter-cli)
