#!/usr/bin/env bash
# Wacom / stylus tablets: which screen the pen is mapped to (Hyprland input:tablet:output).
#   tablet.sh map <monitor>   map the pen to that monitor (e.g. eDP-1, HDMI-A-2)
#   tablet.sh map focused     map it to the monitor that has focus now
#   tablet.sh map all         span every monitor
#   tablet.sh next            move the pen and the focus to the next monitor (pad button 1)
#   tablet.sh list            connected tablets and tools
# Lasts until the next config reload; the permanent default is input.tablet.output in hyprland.lua.
map_to() { hyprctl eval "hl.config({ input = { tablet = { output = '$1' } } })" >/dev/null; }

case "${1:-}" in
    map)
        t=${2:?monitor name, "focused" or "all"}
        case $t in
            focused) t=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name') ;;
            all) t="" ;;
        esac
        map_to "$t"
        notify-send -a tablet "Pen mapped to ${t:-all monitors}" ;;
    next)
        mons=$(hyprctl monitors -j)
        # Same order as the workspaces: internal panel first, then by connector name
        mapfile -t names < <(jq -r 'sort_by([(.name | startswith("eDP") | not), .name])[].name' <<<"$mons")
        cur=$(hyprctl getoption input:tablet:output -j | jq -r '.str // ""')
        # "current" (or all monitors): start from the focused one
        [[ " ${names[*]} " == *" $cur "* ]] || cur=$(jq -r '.[] | select(.focused) | .name' <<<"$mons")
        t=${names[0]}
        for i in "${!names[@]}"; do
            [[ ${names[i]} == "$cur" ]] && t=${names[(i + 1) % ${#names[@]}]}
        done
        map_to "$t"
        hyprctl dispatch "hl.dsp.focus({ monitor = '$t' })" >/dev/null
        notify-send -a tablet -t 1500 -h string:x-canonical-private-synchronous:tablet "Pen on $t" ;;
    list) hyprctl devices -j | jq -r '.tablets[] | "\(.type // "tablet")\t\(.name // .address)"' ;;
    *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
