#!/usr/bin/env bash
# VPN: WireGuard / OpenVPN connections from NetworkManager, plus Pritunl and Tailscale if installed.
#   vpn.sh status   JSON for Waybar (empty, so the module hides, when no VPN is connected)
#   vpn.sh menu     Rofi list: pick one to connect or disconnect; import a WireGuard .conf
refresh_bar() { pkill -RTMIN+12 -x waybar; }

# Pritunl profiles, one "id <TAB> run_state <TAB> connected <TAB> name" line each (nothing without the client)
pt_list() {
    command -v pritunl-client >/dev/null || return 0
    timeout 3 pritunl-client list -j 2>/dev/null |
        jq -r '.[]? | [.id, .run_state, .connected, .name] | @tsv'
}
pt_field() { pt_list | awk -F'\t' -v id="$1" -v n="$2" '$1 == id { print $n }'; }

# pt_start <id> [password]: waits for the tunnel; fails when the client gives up or after 25 s
pt_start() {
    local i
    timeout 10 pritunl-client start "$1" ${2:+--password="$2"} >/dev/null 2>&1 || return 1
    for i in {1..25}; do
        sleep 1
        [[ $(pt_field "$1" 3) == true ]] && return 0
        (( i > 4 )) && [[ $(pt_field "$1" 2) != Active ]] && return 1
    done
    return 1
}
pt_stop() { timeout 10 pritunl-client stop "$1" >/dev/null 2>&1; }

# The password lives in root-only profile files, so we can't know whether one is needed: try without it,
# then ask (PIN, password and/or one-time code, as the server expects)
pt_up() {
    local id=$1 name=$2 pass
    notify-send -a vpn -i network-vpn "Pritunl" "Connecting: $name"
    if ! pt_start "$id"; then
        pt_stop "$id" # otherwise the client keeps retrying
        pass=$(rofi -dmenu -password -l 0 -p "PIN / password" -mesg "Pritunl: could not connect without one" </dev/null) &&
            [[ -n $pass ]] || return 0
        if ! pt_start "$id" "$pass"; then
            pt_stop "$id"
            notify-send -a vpn -u critical -i network-vpn-disconnected "Pritunl" \
                "Could not connect: $name (log: pritunl-client logs $id)"
            return 1
        fi
    fi
    notify-send -a vpn -i network-vpn "Pritunl" "Connected: $name"
}

# "name" lines of the connected VPNs
active() {
    nmcli -t -f NAME,TYPE con show --active 2>/dev/null | awk -F: '$2=="wireguard" || $2=="vpn" {print $1}'
    pt_list | awk -F'\t' '$3 == "true" { print $4 }'
    ts_running && echo Tailscale
}
ts_running() {
    command -v tailscale >/dev/null &&
        [[ $(timeout 3 tailscale status --json 2>/dev/null | jq -r '.BackendState // empty') == Running ]]
}

case "${1:-status}" in
status)
    names=$(active | paste -sd, | sed 's/,/, /g')
    if [[ -z $names ]]; then
        jq -cn '{text: "", tooltip: "", class: "off"}'
    else
        jq -cn --arg t "$names" --arg i $'\U000F0582' '{text: $i, tooltip: ("VPN: " + $t + "\n\nClick: manage"), class: "on"}'
    fi ;;
menu)
    on=$(active)
    items=(); acts=()
    while IFS=: read -r name type; do
        [[ $type == wireguard || $type == vpn ]] || continue
        if grep -qxF "$name" <<<"$on"; then items+=("󰌾  $name  (connected)"); acts+=("down|$name")
        else items+=("󰌿  $name"); acts+=("up|$name"); fi
    done < <(nmcli -t -f NAME,TYPE con show)
    while IFS=$'\t' read -r id state connected name; do
        [[ -n $id ]] || continue
        if [[ $connected == true ]]; then items+=("󰌾  $name  · Pritunl  (connected)"); acts+=("pt-down|$id|$name")
        elif [[ $state == Active ]]; then items+=("󰌾  $name  · Pritunl  (connecting)"); acts+=("pt-down|$id|$name")
        else items+=("󰌿  $name  · Pritunl"); acts+=("pt-up|$id|$name"); fi
    done < <(pt_list)
    if command -v tailscale >/dev/null; then
        if grep -qxF Tailscale <<<"$on"; then items+=("󰌾  Tailscale  (connected)"); acts+=("ts-down|")
        else items+=("󰌿  Tailscale"); acts+=("ts-up|"); fi
    fi
    items+=("󰐕  Import a WireGuard config…"); acts+=("import|")
    idx=$(printf '%s\n' "${items[@]}" | rofi -dmenu -i -no-custom -format i -p VPN) || exit 0
    [[ -n $idx ]] || exit 0
    IFS='|' read -r act name label <<<"${acts[idx]}" # Pritunl: name is the profile id
    case $act in
    pt-up)   pt_up "$name" "$label" ;;
    pt-down) pt_stop "$name" && notify-send -a vpn -i network-vpn-disconnected "Pritunl" "Disconnected: $label" ;;
    up)   nmcli con up id "$name" >/dev/null 2>&1 && notify-send -a vpn -i network-vpn "VPN" "Connected: $name" \
              || notify-send -a vpn -u critical -i network-vpn-disconnected "VPN" "Could not connect: $name" ;;
    down) nmcli con down id "$name" >/dev/null 2>&1 && notify-send -a vpn -i network-vpn-disconnected "VPN" "Disconnected: $name" ;;
    ts-up)
        if url=$(timeout 20 tailscale up 2>&1 | grep -o 'https://login[^ ]*' | head -1) && [[ -n $url ]]; then
            notify-send -a vpn -i network-vpn "Tailscale" "Sign in: $url"; xdg-open "$url" >/dev/null 2>&1
        else notify-send -a vpn -i network-vpn "Tailscale" "Connected"; fi ;;
    ts-down) tailscale down && notify-send -a vpn -i network-vpn-disconnected "Tailscale" "Disconnected" ;;
    import)
        f=$(rofi -dmenu -no-custom -lines 0 -p "Path to the .conf (e.g. ~/Downloads/wg0.conf)" </dev/null) || exit 0
        f=${f/#\~/$HOME}
        [[ -f $f ]] || { notify-send -a vpn -u critical "VPN" "File not found: $f"; exit 1; }
        if nmcli con import type wireguard file "$f" >/dev/null 2>&1; then
            notify-send -a vpn -i network-vpn "VPN" "Imported: ${f##*/}"
        else notify-send -a vpn -u critical "VPN" "Import failed (is it a WireGuard .conf?)"; fi ;;
    esac
    refresh_bar ;;
*)  sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
