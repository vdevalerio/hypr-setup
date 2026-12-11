#!/usr/bin/env bash
# Shell for kitty (shell option in kitty.conf): every terminal opens inside tmux.
# Attaches to a saved session that nobody is using (tmux-continuum restores them when the server
# starts), named sessions first; if all are in use, or there are none, opens a new one.
# Sessions with a numeric name are throwaway: destroy-unattached ends them when their terminal
# closes, so they never pile up in the resurrect saves. Rename one (prefix + $) to keep it
# (the session-renamed hook in tmux.conf drops the option). Falls back to plain zsh.
command -v tmux >/dev/null && [[ -z ${TMUX:-} ]] || exec zsh "$@"

# The first session is always "0" (also created by Hyprland at login): resurrect replaces it
# with the saved ones, and the fixed name keeps this and the login one from making two.
tmux start-server \; has-session 2>/dev/null || tmux new-session -d -s 0 2>/dev/null
# right after the server starts the restore is still running: wait for it
start=$(tmux display-message -p '#{start_time}')
while (( $(date +%s) - start < 4 )); do sleep 0.3; done

# free sessions, named ones before numeric ones
free=$(tmux list-sessions -F '#{session_attached} #{session_name}' |
    awk '$1 == 0 { print ($2 ~ /^[0-9]+$/ ? 1 : 0), $2 }' | sort -k1,1n -s | awk 'NR == 1 { print $2 }')
if [[ -n $free ]]; then
    # set after attaching: an unattached session would be destroyed right away
    [[ $free =~ ^[0-9]+$ ]] && exec tmux attach -t "=$free" \; set-option destroy-unattached on
    exec tmux attach -t "=$free"
fi
exec tmux new-session \; set-option destroy-unattached on
