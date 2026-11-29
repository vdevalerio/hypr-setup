#!/bin/sh
# Starts a program in its own scope inside app.slice, apart from the compositor, so the
# app limits (~/.config/systemd/user/app.slice.d/) apply to it. Without a user manager
# it just runs the program.
#   app.sh <command> [args...]
[ $# -gt 0 ] || { echo "usage: app.sh <command> [args...]" >&2; exit 1; }
[ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/systemd/private" ] || exec "$@"
exec systemd-run --user --scope --quiet --collect --expand-environment=no --slice=app.slice -- "$@"
