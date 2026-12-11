#!/usr/bin/env python3
"""Buttons on the Wacom tablet itself (the "pad"). Hyprland has no binds for them, so read evdev.

Button 1 runs `tablet.sh next`; the others stay with the applications (Krita, Xournal++...).
Needs system/etc/udev/rules.d/70-wacom-pad.rules (`install.sh tablet`).
`tablet-pad.py --print` shows the code of each button pressed.
"""
import fcntl
import glob
import os
import select
import struct
import subprocess
import sys
import time

TABLET = os.path.expanduser("~/.config/hypr/scripts/tablet.sh")
ACTIONS = {0x100: [TABLET, "next"]}  # BTN_0..BTN_3 = 0x100..0x103
EVENT = struct.Struct("llHHi")  # struct input_event
EV_KEY = 1


def find_pads():
    pads = []
    for sys_dir in glob.glob("/sys/class/input/event*"):
        try:
            with open(sys_dir + "/device/name") as f:
                name = f.read().strip()
        except OSError:
            continue
        node = "/dev/input/" + os.path.basename(sys_dir)
        if name.startswith("Wacom") and name.endswith("Pad") and os.access(node, os.R_OK):
            pads.append(node)
    return pads


def listen(node, show):
    with open(node, "rb", buffering=0) as dev:
        while True:
            select.select([dev], [], [])
            data = dev.read(EVENT.size)
            if len(data) < EVENT.size:
                return
            _, _, kind, code, value = EVENT.unpack(data)
            if kind != EV_KEY or value != 1:
                continue
            if show:
                print(f"button code {code:#x}", flush=True)
            elif code in ACTIONS:
                subprocess.run(ACTIONS[code], check=False)


def main():
    show = "--print" in sys.argv
    if not show:
        lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "tablet-pad.lock"), "w")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            return  # already running
    while True:
        for node in find_pads()[:1]:
            try:
                listen(node, show)
            except OSError:
                pass  # unplugged
        time.sleep(3)


if __name__ == "__main__":
    main()
