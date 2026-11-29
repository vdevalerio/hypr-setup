#!/usr/bin/env bash
# Wireless screen on a TV (Miracast or Chromecast, over Wi-Fi: Bluetooth can't carry video). SUPER + CTRL + P.
#   cast.sh                      menu (rofi)
#   cast.sh extend [right|left|above|below]   TV as a SECOND MONITOR: creates the virtual monitor HYPR-TV
#   cast.sh mirror               send an existing screen to the TV
#   cast.sh stop                 closes the app (the virtual monitor and the firewall ports go with it)
# Both open GNOME Network Displays: pick the TV there, then the screen in the share dialog (extend: HYPR-TV).
OUTPUT=HYPR-TV
APP=gnome-network-displays
LOCK=${XDG_RUNTIME_DIR:-/tmp}/hypr-cast.lock
HELPER=/usr/local/bin/hypr-cast-firewall
S=~/.config/hypr/scripts

note() { notify-send -a cast "$@"; }
firewall() { [ -x "$HELPER" ] && sudo -n "$HELPER" "$1" 2>/dev/null; }

cleanup() {
    firewall close
    hyprctl monitors -j | jq -e --arg n "$OUTPUT" 'any(.[]; .name == $n)' >/dev/null &&
        hyprctl output remove "$OUTPUT" >/dev/null
}

add_output() { # add_output <right|left|above|below>
    local pos
    case $1 in
        right | left) pos=auto-$1 ;;
        above) pos=auto-up ;;
        below) pos=auto-down ;;
        *) echo "position: right, left, above or below" >&2; exit 1 ;;
    esac
    hyprctl output create headless "$OUTPUT" >/dev/null || return 1
    # 1080p at 30 Hz: what Miracast TVs accept; scale 1 whatever the laptop uses
    hyprctl eval "hl.monitor({ output = '$OUTPUT', mode = '1920x1080@30', position = '$pos', scale = 1 })" >/dev/null
}

start() { # start extend|mirror [position]
    command -v "$APP" >/dev/null || { note -u critical "Cast not installed" "Run: ./install.sh cast"; exit 1; }
    exec 9>"$LOCK"
    flock -n 9 || { note "Already casting" "Close the Network Displays window first (cast.sh stop)"; exit 0; }
    trap cleanup EXIT
    trap 'exit 130' INT TERM HUP
    firewall open || note -u critical "Firewall not opened" "The TV may fail to connect. Run: ./install.sh cast"
    systemctl is-active -q avahi-daemon || note "avahi-daemon is off" "Chromecast TVs won't be listed. Run: ./install.sh cast"
    if [ "$1" = extend ]; then
        add_output "${2:-right}" || { note -u critical "Cast" "Could not create the virtual monitor"; exit 1; }
        note -t 15000 "TV as second monitor" "Pick the TV, then share the screen $OUTPUT. SUPER + SHIFT + O sends a window there."
    else
        note -t 10000 "Mirror to TV" "Pick the TV, then the screen to share."
    fi
    # 9>&-: the app must not keep the lock if something it spawns outlives it
    "$S/app.sh" "$APP" 9>&-
}

menu() {
    local choice
    choice=$(printf '%s\n' "󰍺  TV as second monitor (right)" "󰍺  TV as second monitor (left)" \
        "󰍺  TV as second monitor (above)" "󰍹  Mirror a screen on the TV" "󰅖  Stop casting" |
        rofi -dmenu -i -no-custom -format i -p "Cast to TV") || exit 0
    case $choice in
        0) start extend right ;;
        1) start extend left ;;
        2) start extend above ;;
        3) start mirror ;;
        4) stop ;;
    esac
}

stop() { pkill -f "(^|/)$APP\$"; flock -w 5 "$LOCK" true; cleanup; }

case ${1:-} in
    "") menu ;;
    extend) start extend "${2:-right}" ;;
    mirror) start mirror ;;
    stop) stop ;;
    *) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
