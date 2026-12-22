# Waybar

Top bar made of floating "islands". Config: `~/.config/waybar/config.jsonc`,
style in `style.css`; `colors.css` and `font.css` are generated. It runs under
`scripts/bar.sh`, a supervisor that restarts it if it crashes.

| Island | Content |
| --- | --- |
| Left | Launcher button, workspaces, submap indicator (e.g. resize mode), then the focused window title |
| Center | Clock (calendar in the tooltip) and the now-playing track (`playerctl`) |
| Tray | Drawer: hover the `󰅁` button for background apps (Spotify, KeePassXC…), Wi-Fi, Bluetooth and the input method. Apps that report themselves as "passive" are shown too. KeePassXC needs *Settings → General → Show a system tray icon*. |
| Monitor | Summary: CPU, memory, temperature (+ GPU, disk, memory pressure when they need attention); hover opens a drawer with GPU, disk, Claude usage |
| Status | To-do count, updates badge, VPN, volume, battery |
| Actions | Clipboard, recording indicator, notification center, control center, power menu |

## Mouse

| Where | Action |
| --- | --- |
| Workspaces | Click to switch; right-click lists the open windows |
| Volume | Click mute · right-click pavucontrol · scroll volume |
| Battery | Scroll changes the brightness of the monitor under the cursor |
| Clipboard | Icon only; hover for the number of items and the latest ones; click opens the picker (`clipboard.sh`) |
| To-do | Hover for the tasks · click opens the to-do menu ([todo](../todo/README.md)) |
| Clock | Hover for the calendar |
| Monitor summary | Hover reveals GPU, disk and Claude usage; its tooltip has load, swap, fans; click opens the system monitor (`sysmon.sh top`) |
| `󰀦 RAM N%` | Added to the summary only while programs stall for lack of RAM; hover for the largest processes, click opens btop ([limits](../system/README.md#resource-limits)) |

`SUPER + SHIFT + B` hides/shows the bar.

## Long titles and big fonts

The bar cannot scroll, so when the font is bigger (`SUPER + ALT + =`) the right end can be pushed
off screen. To prevent it, the monitoring island is one summary (details in a hover drawer), the clipboard shows only its icon,
the window title is cut at 30 characters and the music title length shrinks
with the font (`2400 / font %` characters, at least 12; `scripts/media.sh`). If it still overflows at a
very large font, lower `max-length` of `hyprland/window` in `config.jsonc`. New modules go in a drawer
(`group/tray-drawer`, `group/monitor`) or show up only when they have something to say (like `custom/updates`),
never as one more always-visible item.

## Reloading

- CSS reloads by itself.
- Config: `pkill -USR2 -x waybar`.
- To start it from a script use `hyprctl dispatch 'hl.dsp.exec_cmd("…")'`.

## Pitfalls

- `on-click` commands must be wrapped in `setsid -f` or they freeze.
- The packaged `waybar` 0.15 cannot switch workspaces under a Lua config, so
  `waybar-git` is used until 0.16.
- The built-in `mpris` module crashes; `custom/media` is used instead.
