#!/usr/bin/env bash
# Claude Code "Notification" hook: plays a short sound along with the desktop notification
# (Claude finished and is waiting, or needs a permission). Silent in Do Not Disturb.
# Other sound: CLAUDE_NOTIFY_SOUND=/path/to/file in the "env" block of ~/.claude/settings.json.
sound="${CLAUDE_NOTIFY_SOUND:-/usr/share/sounds/freedesktop/stereo/complete.oga}"

[[ -r $sound ]] || exit 0
[[ $(timeout 1 swaync-client -D 2>/dev/null) == true ]] && exit 0
timeout 10 pw-play "$sound" >/dev/null 2>&1
exit 0
