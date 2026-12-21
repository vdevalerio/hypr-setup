#!/usr/bin/env bash
# Waybar monitoring island: summary (CPU, RAM, temperature) and GPU/temperature details (disk uses the native module).
#   sysmon.sh gpu    (continuous) usage of the busiest GPU; tooltip with each card (usage, temperature, VRAM, power draw)
#   sysmon.sh temp   CPU temperature; tooltip with all sensors
#   sysmon.sh pressure  memory-pressure warning (empty while there is no pressure)
#   sysmon.sh summary   (continuous) CPU · RAM · temperature, plus GPU/disk/pressure when they need attention
#   sysmon.sh top    opens btop in a floating window
# NVIDIA is only queried if it is already awake (D0): nvidia-smi would take the card out of
# power-saving mode (RTD3) on every reading.
WARN=75 CRIT=90   # °C
UWARN=85 UCRIT=98 # GPU usage % (the iGPU goes above 60% just compositing the screen with a video wallpaper)
declare -A AMD_BUSY   # average iGPU usage per card (filled in by gpu mode)

hwmon_by_name() {   # path of the hwmon with this name (k10temp, coretemp, amdgpu, nvme...)
    local h
    for h in /sys/class/hwmon/hwmon*; do
        [[ $(<"$h/name") == "$1" ]] 2>/dev/null && { echo "$h"; return 0; }
    done
    return 1
}

milli() { local v; v=$(<"$1") 2>/dev/null && echo $(( v / 1000 )); }   # m°C → °C

cpu_temp() {
    local h
    for name in k10temp zenpower coretemp; do
        h=$(hwmon_by_name "$name") && { milli "$h/temp1_input"; return; }
    done
    h=/sys/class/thermal/thermal_zone0/temp; [[ -r $h ]] && milli "$h"
}

klass() {   # value, warning, critical → CSS class
    (( $1 >= $3 )) && echo critical && return
    (( $1 >= $2 )) && echo warning && return
    echo normal
}

json() {   # text, tooltip, class, percentage
    jq -cn --arg t "$1" --arg tt "$2" --arg c "$3" --argjson p "${4:-0}" \
        '{text: $t, tooltip: $tt, class: $c, percentage: $p}'
}

# Graphics cards: one "name|usage|temp|vram_used_MiB|vram_total_MiB|watts" line per card
gpus() {
    local card dev vendor used total temp busy h w
    for card in /sys/class/drm/card[0-9]; do
        dev=$card/device; vendor=$(<"$dev/vendor") 2>/dev/null || continue
        case $vendor in
        0x1002)   # AMD (amdgpu)
            [[ -r $dev/gpu_busy_percent ]] || continue
            busy=${AMD_BUSY[$card]:-$(<"$dev/gpu_busy_percent")}
            used=$(( $(<"$dev/mem_info_vram_used") / 1048576 ))
            total=$(( $(<"$dev/mem_info_vram_total") / 1048576 ))
            h=$(echo "$dev"/hwmon/hwmon*)
            temp=$(milli "$h/temp1_input")
            w=$(<"$h/power1_input") 2>/dev/null || w=$(<"$h/power1_average") 2>/dev/null || w=
            [[ -n $w ]] && w=$(awk "BEGIN{printf \"%.1f W (whole chip)\", $w/1000000}")
            echo "AMD Radeon|$busy|${temp:-?}|$used|$total|$w" ;;
        0x10de)   # NVIDIA
            if [[ $(<"$dev/power/runtime_status") != active ]] 2>/dev/null; then
                echo "NVIDIA|off|||||"; continue
            fi
            command -v nvidia-smi >/dev/null || continue
            nvidia-smi --query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw \
                --format=csv,noheader,nounits 2>/dev/null |
                awk -F', *' '{sub(/^NVIDIA GeForce /, "", $1); sub(/ Laptop GPU$/, "", $1);
                              printf "%s|%s|%s|%s|%s|%.1f W\n", $1, $2, $3, $4, $5, $6}' ;;
        esac
    done
}

case ${1:-} in
gpu)   # continuous: the iGPU reading jumps between 0 and 100 → sample every 0.1 s, publish the average every 3 s
    declare -A sum
    amd=()
    for card in /sys/class/drm/card[0-9]; do [[ -r $card/device/gpu_busy_percent ]] && amd+=("$card"); done
    exec {tick}<> <(:)   # `read -t` nesse fd waits without spawning a process (sleep would cost a fork per sample)
    while :; do
        sum=()
        for (( i = 0; i < 30; i++ )); do
            for card in "${amd[@]}"; do sum[$card]=$(( ${sum[$card]:-0} + $(<"$card/device/gpu_busy_percent") )); done
            read -rt 0.1 -u "$tick"
        done
        for card in "${amd[@]}"; do AMD_BUSY[$card]=$(( sum[$card] / 30 )); done

        max=0 maxtemp=0 tip=""
        while IFS='|' read -r name busy temp used total w; do
            if [[ $busy == off ]]; then
                tip+="${tip:+\n}$name: asleep (power saving)"; continue
            fi
            (( busy > max )) && max=$busy
            [[ $temp =~ ^[0-9]+$ ]] && (( temp > maxtemp )) && maxtemp=$temp
            tip+="${tip:+\n}<b>$name</b>  $busy%  ·  ${temp}°C  ·  VRAM ${used}/${total} MiB${w:+  ·  $w}"
        done < <(gpus)
        if [[ -z $tip ]]; then
            json "" "" hidden 0 || exit   # Waybar closed the pipe: exit
            continue
        fi
        c=$(klass "$max" $UWARN $UCRIT)
        [[ $(klass "$maxtemp" $WARN $CRIT) == critical ]] && c=critical
        echo "$max $c" > "${XDG_RUNTIME_DIR:-/tmp}/sysmon-gpu"   # read by summary mode
        json "$max%" "$(printf '%b' "$tip\n\nClick: btop")" "$c" "$max" || exit
    done ;;
temp)
    t=$(cpu_temp); t=${t:-0}
    tip="<b>CPU</b>  ${t}°C"
    while IFS='|' read -r name busy temp _; do
        [[ $temp =~ ^[0-9]+$ ]] && tip+="\n<b>$name</b>  ${temp}°C"
    done < <(gpus)
    h=$(hwmon_by_name nvme) && tip+="\n<b>NVMe</b>  $(milli "$h/temp1_input")°C"
    if h=$(hwmon_by_name acer) && [[ -r $h/fan1_input ]]; then   # acer_wmi predator_v4 (install.sh thermal)
        tip+="\n<b>Fans</b>  CPU $(<"$h/fan1_input") rpm  ·  GPU $(<"$h/fan2_input") rpm"
        pf=$(cat /sys/class/platform-profile/*/profile 2>/dev/null | head -1)
        [[ -n $pf ]] && tip+="\n<b>Thermal profile</b>  $pf"
    fi
    json "${t}°" "$(printf '%b' "$tip\n\nClick: btop")" "$(klass "$t" $WARN $CRIT)" "$t" ;;
pressure)   # hidden unless programs are stalling for lack of RAM (kernel PSI, % of the last 10 s)
    read -r _ avg _ < /proc/pressure/memory
    p=${avg#avg10=}; p=${p%.*}
    if (( p < 10 )); then json "" "" hidden 0; exit; fi
    tip="<b>Memory pressure</b>  $p% of the time waiting for RAM"
    cg=/sys/fs/cgroup/user.slice/user-$UID.slice/user@$UID.service/app.slice
    if [[ -r $cg/memory.current ]]; then
        tip+="\nApps: $(numfmt --to=iec "$(<"$cg/memory.current")") of $(numfmt --to=iec "$(<"$cg/memory.high")" 2>/dev/null || echo "no limit")"
    fi
    tip+="\n\nLargest processes:"
    while read -r rss comm; do
        comm=${comm//&/&amp;}; comm=${comm//</&lt;}
        tip+="\n$(numfmt --to=iec $((rss * 1024)))  ${comm//\\/}"
    done < <(ps -eo rss=,comm= --sort=-rss | head -5)
    json "$(printf '\U000F0026') RAM $p%" "$(printf '%b' "$tip\n\nClick: btop")" "$(klass "$p" 10 30)" "$p" ;;
summary)   # continuous: CPU · RAM · temperature; GPU, disk and memory pressure only when they need attention
    colors=~/.config/waybar/colors.css
    hex() { sed -n "s/^@define-color $1 \(#[0-9a-fA-F]*\);/\1/p" "$colors"; }
    YEL=$(hex yellow) RED=$(hex red); YEL=${YEL:-#f9e2af} RED=${RED:-#f38ba8}
    I_CPU=$(printf '\U000F0EE0') I_RAM=$(printf '\U000F035B') I_TEMP=$(printf '\U000F050F')
    I_GPU=$(printf '\U000F08AE') I_DISK=$(printf '\U000F02CA') I_PSI=$(printf '\U000F0026')
    rank() { case $1 in critical) echo 2 ;; warning) echo 1 ;; *) echo 0 ;; esac; }
    paint() {   # class, text → text in the state color (normal: unchanged)
        case $1 in critical) echo "<span color='$RED'>$2</span>" ;; warning) echo "<span color='$YEL'>$2</span>" ;; *) echo "$2" ;; esac
    }
    exec {tick}<> <(:)
    read -r _ u n s i w q sq st _ < /proc/stat; pbusy=$((u + n + s + q + sq + st)); ptotal=$((pbusy + i + w))
    tickn=0 disk=0
    while :; do
        read -rt 2 -u "$tick"
        read -r _ u n s i w q sq st _ < /proc/stat
        busy=$((u + n + s + q + sq + st)); total=$((busy + i + w))
        cpu=$(( total > ptotal ? 100 * (busy - pbusy) / (total - ptotal) : 0 )); pbusy=$busy ptotal=$total
        while read -r k v _; do
            case $k in MemTotal:) mt=$v ;; MemAvailable:) ma=$v ;; SwapTotal:) stt=$v ;; SwapFree:) sf=$v ;; esac
        done < /proc/meminfo
        mem=$(( 100 * (mt - ma) / mt ))
        t=$(cpu_temp); t=${t:-0}
        (( tickn++ % 30 == 0 )) && { disk=$(df --output=pcent / | tail -1); disk=${disk//[ %]/}; }
        read -r _ avg _ < /proc/pressure/memory; p=${avg#avg10=}; p=${p%.*}
        read -r gpu gc _ 2>/dev/null < "${XDG_RUNTIME_DIR:-/tmp}/sysmon-gpu" || gc=normal

        cc=$(klass "$cpu" 70 90) mc=$(klass "$mem" 75 90) tc=$(klass "$t" $WARN $CRIT)
        dc=$(klass "$disk" 80 92) pc=$(klass "$p" 10 30)
        text="$(paint "$cc" "$I_CPU $cpu%")  $(paint "$mc" "$I_RAM $mem%")  $(paint "$tc" "$I_TEMP ${t}°")"
        [[ $gc != normal ]] && text+="  $(paint "$gc" "$I_GPU $gpu%")"
        [[ $pc != normal ]] && text+="  $(paint "$pc" "$I_PSI RAM $p%")"
        [[ $dc != normal ]] && text+="  $(paint "$dc" "$I_DISK $disk%")"
        worst=normal
        for c in "$cc" "$mc" "$tc" "$gc" "$pc" "$dc"; do (( $(rank "$c") > $(rank "$worst") )) && worst=$c; done
        tip="<b>CPU</b>  $cpu%  ·  load $(cut -d' ' -f1-3 /proc/loadavg)\n<b>RAM</b>  $(( (mt - ma) / 1048576 )).$(( (mt - ma) % 1048576 * 10 / 1048576 )) / $(( mt / 1048576 )) GiB"
        (( stt > 0 )) && tip+="  ·  swap $(( (stt - sf) / 1024 )) MiB"
        tip+="\n<b>CPU temp</b>  ${t}°C"
        if h=$(hwmon_by_name acer) && [[ -r $h/fan1_input ]]; then
            tip+="  ·  fans $(<"$h/fan1_input") / $(<"$h/fan2_input") rpm"
        fi
        tip+="\n<b>Disk /</b>  $disk% used"
        (( p > 0 )) && tip+="\n<b>Memory pressure</b>  $p% of the time waiting for RAM"
        if [[ $pc != normal ]]; then   # who is holding the RAM (ps only runs under pressure)
            tip+="\n\nLargest processes:"
            while read -r rss comm; do
                comm=${comm//&/&amp;}; comm=${comm//</&lt;}
                tip+="\n$(numfmt --to=iec $((rss * 1024)))  ${comm//\\/}"
            done < <(ps -eo rss=,comm= --sort=-rss | head -5)
        fi
        json "$text" "$(printf '%b' "$tip\n\nHover: GPU, disk, Claude · Click: btop")" "$worst" "$cpu" || exit
    done ;;
top)
    pgrep -x btop >/dev/null && exec hyprctl dispatch 'hl.dsp.focus({ window = "class:btop-float" })'
    exec "$(dirname "$0")/app.sh" kitty --class btop-float -e btop ;;   # size: btop-size rule (rules.lua)
*)  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
