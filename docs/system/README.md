# System and maintenance

## install.sh

| Command | Does |
| --- | --- |
| `./install.sh` | Full install |
| `./install.sh dotfiles` | Copy configs from the repo to `~` |
| `./install.sh save` | Copy the live configs into `dotfiles/` (do this after changing anything) |
| `./install.sh nvim` | Plugins, parsers, LSPs |
| `./install.sh sddm` | Login screen theme (sudo) |
| `./install.sh boot` | GRUB theme and Plymouth splash |
| `./install.sh extras` | Firewall, zram, fallback kernel, battery limit |
| `./install.sh data` | SQL / Docker profile and the tools that make their output readable (lazydocker, dive, fx, csvlens…) |
| `./install.sh ssh-key '<pubkey>'` | Authorize a public key for remote login (no sudo) |
| `./install.sh ssh` | Key-only sshd (root and passwords off, `AllowUsers`, rate limit in nftables) (sudo); then forward the router port to this PC |
| `./install.sh limits` | Desktop priority and Docker ceiling (sudo); see Resource limits |
| `./install.sh tts` | Piper natural voices |
| `./install.sh gaming` | Steam, GameMode, MangoHud |
| `./install.sh claude` | Claude Code settings and status line |
| `./install.sh wipe --dry-run` | Preview the factory reset (destructive without the flag) |

Anything that needs sudo is run by you: `! ./install.sh <cmd>`.

## Updating

`update` (alias for `scripts/update.sh`): shows Arch news first, takes a
package + `/etc` snapshot and a Timeshift rollback point, updates repos and AUR,
then rebuilds what is needed. The bar shows pending updates.

## Backup

Keys, keyring, KeePassXC config, to-do list, private settings
(`~/.config/hypr-setup`) and the `BACKUP_EXTRA_PATHS` folders go to Google Drive.
Nothing in `~/Projects` is copied: push your code.

```sh
backup setup           # first time: authorize Google Drive, create the repo
backup run             # backup now (a daily timer also runs it)
backup status          # last backup and size
backup list            # versions
backup restore latest ~/restored
```

Keep the repository password (`~/.config/restic/password`) in KeePassXC; without
it nothing can be recovered.

## Testing a full install

`test/vm.sh` boots a QEMU/KVM Arch VM (ssh `localhost:2222`, user `tester`) to run
the installer safely.

## GPU

Everything long-running is wrapped in `scripts/igpu.sh` so only Hyprland holds
the NVIDIA device and the dGPU can sleep. Use `prime-run` for games that need it.

## Casting to a TV

`./install.sh cast` installs `gnome-network-displays` and its codecs, the root helper
`/usr/local/bin/hypr-cast-firewall` (with its sudoers rule) and enables `avahi-daemon`. The helper adds the
firewall rules only while `cast.sh` runs and removes them afterwards.

## Resource limits

Heavy processes are throttled, never killed.

| Where | What |
| --- | --- |
| `~/.config/systemd/user/app.slice.d/` | All apps: `CPUQuota=1400%`, `MemoryHigh=11G` |
| `~/.config/systemd/user/tmux-spawn-.scope.d/` | Puts tmux panes in `app.slice` |
| `system/etc/systemd/system/containers.slice` | Docker containers: `CPUQuota=800%`, `MemoryHigh=5G` (`cgroup-parent` in `/etc/docker/daemon.json`) |
| `system/etc/systemd/system/session-.scope.d/` | Desktop: `CPUWeight=500`, `MemoryLow=2G` (parents `user.slice` and `user-.slice` carry the `MemoryLow` too) |

`capped [-c threads] [-m memory] <command>` limits a single task further
(default 8 threads, 6G). `capped -s` limits the calling shell instead; Claude
Code uses it for heavy commands (rule `~/.claude/rules/heavy-commands.md`,
enforced by the `PreToolUse` hook `~/.claude/hooks/capped-guard.mjs`; `./install.sh claude`).

After `./install.sh limits`: `sudo systemctl restart docker` (stops running
containers) and log out and in.

Check:

```sh
cat /proc/self/cgroup                       # a terminal must be under app.slice
systemctl --user show app.slice -p MemoryHigh -p CPUQuotaPerSecUSec
docker info -f '{{.CgroupDriver}}'; systemctl status containers.slice
systemd-cgtop
```

## Repo workflow

Live files are the source of truth: edit, test, `./install.sh save`, commit,
push.
