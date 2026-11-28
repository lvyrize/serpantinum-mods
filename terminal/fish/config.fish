source /usr/share/cachyos-fish-config/cachyos-config.fish

# Spinning Arch logo + boxed fastfetch (see ~/.config/fastfetch/archfetch.py)
function fish_greeting
    python3 ~/.config/fastfetch/archfetch.py
end
alias fetch 'python3 ~/.config/fastfetch/archfetch.py'

# The logo keeps spinning in the background while the prompt is idle, with no
# time limit. It stops when a command runs or the shell exits, and also when a
# key would move the screen under it (Enter on an empty line, Ctrl+C, Ctrl+L,
# Tab's completion menu), so it never draws over the wrong lines.
function __archfetch_stop --on-event fish_preexec --on-event fish_exit
    set -l f (set -q XDG_RUNTIME_DIR; and echo $XDG_RUNTIME_DIR; or echo /tmp)/archfetch-$fish_pid.pid
    if test -f $f
        command kill (cat $f) 2>/dev/null
        command rm -f $f
    end
end

function __archfetch_bind_keys
    for mode in default insert
        bind -M $mode enter '__archfetch_stop; commandline -f execute'
        bind -M $mode ctrl-c '__archfetch_stop; commandline -f cancel-commandline'
        bind -M $mode ctrl-l '__archfetch_stop; commandline -f clear-screen'
        bind -M $mode tab '__archfetch_stop; commandline -f complete'
    end
end
status is-interactive; and __archfetch_bind_keys
