function kill
    if test "$argv" = vesktop
        pkill -f vesktop/app
        return
    end

    # Same as fish's built-in kill function
    set -l args (__fish_expand_pid_args $argv)
    and command kill $args
end
