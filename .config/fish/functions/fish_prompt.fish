# Minimal prompt: cwd, git branch (+ dirty markers, configured in
# config.fish), status-colored arrow. Catppuccin mocha hues matching
# config.fish: blue cwd, overlay1 branch, green/red arrow on exit status.
function fish_prompt
    set -l last $status

    echo -n -s (set_color 89b4fa) (prompt_pwd) (set_color normal)
    echo -n -s (set_color 7f849c) (fish_git_prompt " %s") (set_color normal)

    if test $last -eq 0
        set_color a6e3a1
    else
        set_color f38ba8
    end
    echo -n " ❯ "
    set_color normal
end
