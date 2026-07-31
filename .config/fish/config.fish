# Hand-rolled fish config — no framework, everything explicit.
# Bootstrap: ln -s ~/src/workspace/.config/fish ~/.config/fish
# Reload with `exec fish`, or just open a new pane — every pane runs fish.
#
# How a shell gets here: Ghostty launches tmux (ghostty/config `command =`),
# tmux launches fish (tmux/tmux.conf `default-shell`), so this file runs
# for every pane without touching the login shell — chsh is optional.

# ── Environment (all shells, including non-interactive) ──────────────
set -gx EDITOR nvim
set -gx VISUAL nvim

# Homebrew first on PATH; fish_add_path dedupes across reloads.
# (/usr/local/bin on an Intel Mac — same caveat as the tmux/ghostty paths.)
fish_add_path /opt/homebrew/bin /opt/homebrew/sbin

# node via fnm (brew, see README); --use-on-cd switches versions on
# .node-version / .nvmrc. Outside the interactive guard so -c shells
# (e.g. VS Code's `fish -l -c "pnpm run dev"`) get node on PATH too.
if command -q fnm
    fnm env --use-on-cd | source
end

# Claude VM (UTM) workflow: vm-in / vm-out in functions/ copy the current
# repo into a credential-free guest and pull Claude's commits back as
# patches. They ssh to the `claude-vm` alias; override with CLAUDE_VM.

if status is-interactive
    # ── Interactive setup ────────────────────────────────────────────
    set -g fish_greeting ""    # no banner; the tmux status line is enough

    # fzf key bindings: C-r history, C-t files (needs fzf ≥ 0.48).
    if command -q fzf
        fzf --fish | source
    end

    # ── Abbreviations ────────────────────────────────────────────────
    # abbr over alias: expands inline, so history stays greppable
    # full-form.
    abbr -a v nvim
    abbr -a lg lazygit
    abbr -a gs git status
    # Re-attach the session Ghostty auto-creates — for SSH / other
    # terminals, where the ⌘ keybinds don't exist and Ghostty isn't the
    # one running tmux.
    abbr -a ta tmux new-session -A -s main

    # ── Prompt ───────────────────────────────────────────────────────
    # Defined in functions/fish_prompt.fish; these tune its git segment.
    set -g __fish_git_prompt_showdirtystate 1
    set -g __fish_git_prompt_showuntrackedfiles 1
    set -g __fish_git_prompt_char_dirtystate "*"
    set -g __fish_git_prompt_char_untrackedfiles "?"

    # ── Colors (catppuccin mocha, matching tmux status line & nvim) ──
    # set -g, not -U: universal variables persist in fish_variables,
    # which is machine state and gitignored — globals keep this file
    # the source of truth on every machine.
    set -g fish_color_normal cdd6f4
    set -g fish_color_command 89b4fa
    set -g fish_color_keyword f38ba8
    set -g fish_color_quote a6e3a1
    set -g fish_color_redirection f5c2e7
    set -g fish_color_end fab387
    set -g fish_color_error f38ba8
    set -g fish_color_param f2cdcd
    set -g fish_color_option a6e3a1
    set -g fish_color_comment 7f849c
    set -g fish_color_operator f5c2e7
    set -g fish_color_escape eba0ac
    set -g fish_color_autosuggestion 6c7086
    set -g fish_color_cancel f38ba8
    set -g fish_color_valid_path --underline
    set -g fish_color_selection --background=313244
    set -g fish_color_search_match --background=313244
    set -g fish_pager_color_prefix f5c2e7 --bold
    set -g fish_pager_color_completion cdd6f4
    set -g fish_pager_color_description 6c7086
    set -g fish_pager_color_selected_background --background=313244
end
