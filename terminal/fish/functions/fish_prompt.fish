# Two-line framed prompt, matching the archfetch info card:
#   ╭─  lvyrize in ~/.config/fish on  main *
#   ╰─❯                                   (right side: ✘ status · took 3.2s)
# Colors come from matugen (universal __rice_* variables set by
# ~/.config/fish/prompt-colors.fish). archfetch.py assumes this prints a blank
# line and then 2 lines (PROMPT_LINES). Delete this file and fish_right_prompt.fish
# for the CachyOS default prompt.
function fish_prompt
    set -g __rice_last_status $status

    # fallbacks until matugen has run once
    set -q __rice_frame; or set -l __rice_frame 4e444a
    set -q __rice_user; or set -l __rice_user f4b2e3
    set -q __rice_path; or set -l __rice_path f5b9a4
    set -q __rice_git; or set -l __rice_git dbbed1
    set -q __rice_dim; or set -l __rice_dim 9b8d95
    set -q __rice_ok; or set -l __rice_ok f4b2e3
    set -q __rice_err; or set -l __rice_err ffb4ab
    set -q __rice_warn; or set -l __rice_warn faba72

    # git branch, and whether the work tree is dirty
    set -l branch (command git symbolic-ref --short HEAD 2>/dev/null; or command git rev-parse --short HEAD 2>/dev/null)
    set -l dirty
    if test -n "$branch"; and not command git diff --quiet --ignore-submodules HEAD 2>/dev/null
        set dirty 1
    end

    echo
    set_color $__rice_frame; echo -n '╭─ '
    set_color $__rice_user; echo -n '  '
    set_color --bold $__rice_user; echo -n $USER
    set_color normal; set_color $__rice_dim; echo -n ' in '
    set_color --bold $__rice_path; echo -n (prompt_pwd --dir-length 1 --full-length-dirs 2)
    set_color normal
    if test -n "$branch"
        set_color $__rice_dim; echo -n ' on '
        set_color $__rice_git; echo -n ' '$branch
        if test -n "$dirty"
            set_color $__rice_warn; echo -n ' *'
        end
    end
    echo

    set_color $__rice_frame; echo -n '╰─'
    if test $__rice_last_status -ne 0
        set_color --bold $__rice_err
    else
        set_color --bold $__rice_ok
    end
    echo -n '❯ '
    set_color normal
end
