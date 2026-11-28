# Right side of the prompt's second line, only when there is something to say: ✘ status · took 3.2s
function fish_right_prompt
    set -q __rice_dim; or set -l __rice_dim 9b8d95
    set -q __rice_err; or set -l __rice_err ffb4ab
    set -l sep (set_color $__rice_dim)' · '
    set -l parts
    if set -q __rice_last_status; and test "$__rice_last_status" -ne 0
        set -a parts (set_color $__rice_err)'✘ '$__rice_last_status
    end
    if test "$CMD_DURATION" -gt 2000 2>/dev/null
        set -a parts (set_color $__rice_dim)'took '(math -s1 $CMD_DURATION / 1000)'s'
    end
    echo -n (string join -- $sep $parts)
    set_color normal
end
