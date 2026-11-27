#!/usr/bin/env bash
# Logs what is using the GPU every 2 seconds while you play, to track down FPS drops.
# Usage:  ~/.config/serpantinum-mods/tools/gpu-log.sh [minutes]     (default 5, Ctrl+C to stop)
# Output: ~/.local/state/serpantinum-mods/gpu-log.txt
MIN="${1:-5}"
D=$(dirname "$(ls /sys/class/drm/card*/device/gpu_busy_percent | head -1)")
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/gpu-log.txt"
mkdir -p "$(dirname "$OUT")"

# GPU time per process in ns: only the /dev/dri file handles are read, in a single awk pass,
# and each GPU context (client id) is counted once even if several handles share it.
snap() {
    find /proc/[0-9]*/fd -lname '/dev/dri/*' 2>/dev/null | sed 's|/fd/|/fdinfo/|' |
    xargs -r awk 'FNR==1{split(FILENAME,a,"/"); pid=a[3]; id=""}
                  /^drm-client-id/{id=$2}
                  /^drm-engine-(gfx|compute|dec|enc)/{if(id!="") e[pid" "id" "$1]=$2}
                  END{for(k in e){split(k,b," "); t[b[1]]+=e[k]} for(p in t) print p, t[p]}' 2>/dev/null
}

echo "Logging for $MIN min to $OUT (Ctrl+C to stop)"
echo "# $(date '+%F %T')  time | sonora | GPU busy | sclk | VRAM used | spill(GTT) | top GPU users (% of GPU)" > "$OUT"
declare -A prev; while read -r p v; do prev[$p]=$v; done < <(snap)
end=$((SECONDS + MIN * 60))
while [ $SECONDS -lt $end ]; do
    sleep 2
    top=""
    while read -r p v; do
        d=$(( v - ${prev[$p]:-$v} )); prev[$p]=$v
        [ $d -gt 20000000 ] && top+="$(( d / 20000000 ))% $(cut -c1-15 /proc/$p/comm 2>/dev/null),"
    done < <(snap)
    top=$(tr ',' '\n' <<<"$top" | grep . | sort -rn | head -5 | paste -sd',' | sed 's/,/, /g')
    printf '%s | sonora %-7s | busy %3s%% | %5s | VRAM %5d MiB | GTT %4d MiB | %s\n' \
        "$(date +%T)" "$(playerctl -p sonora status 2>/dev/null || echo closed)" "$(cat "$D"/gpu_busy_percent)" \
        "$(grep '\*' "$D"/pp_dpm_sclk | awk '{print $2}')" "$(( $(cat "$D"/mem_info_vram_used) / 1048576 ))" \
        "$(( $(cat "$D"/mem_info_gtt_used) / 1048576 ))" "$top" >> "$OUT"
done
echo "Done: $OUT"
