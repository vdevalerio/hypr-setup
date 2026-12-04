#!/usr/bin/env bash
# Media keys. Plain "playerctl" acts on the first player on the bus, which may be an idle browser.
#   mediakey.sh play-pause | next | previous   pause what is playing, else resume the last one paused
#   mediakey.sh player                         print the player these commands would act on
LAST="${XDG_RUNTIME_DIR:-/tmp}/mediakey.last"

# "status name" per player; Chromium's generic name goes last (Spotify exposes itself under it too)
list=$(playerctl -l 2>/dev/null | awk '/^chromium\./ { late = late $0 "\n"; next } 1; END { printf "%s", late }' |
    while read -r p; do echo "$(playerctl -p "$p" status 2>/dev/null) $p"; done)
playing=$(awk '$1 == "Playing" { print $2 }' <<<"$list")
paused=$(awk '$1 == "Paused" { print $2 }' <<<"$list")

target=$(head -n1 <<<"$playing")
if [[ -z $target ]]; then
    last=$(cat "$LAST" 2>/dev/null)
    target=$(grep -xF -- "$last" <<<"$paused" || head -n1 <<<"$paused")
fi

case "${1:-}" in
player) echo "$target" ;;
play-pause)
    [[ -n $target ]] || exit 0
    echo "$target" >"$LAST"
    if [[ -n $playing ]]; then
        while read -r p; do playerctl -p "$p" pause; done <<<"$playing"
    else
        playerctl -p "$target" play
    fi ;;
next | previous) [[ -n $target ]] && playerctl -p "$target" "$1" ;;
*) sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
