#!/usr/bin/env python3
"""Push-to-talk + double-tap-to-lock for Hex dictation under Hyprland.

Hyprland binds F9 press -> `hex-dictate.py press`
              F9 release -> `hex-dictate.py release`

Behavior:
  * Hold F9              -> records while held, transcribes on release.
  * Double-tap F9        -> starts a locked (hands-free) recording.
  * Press F9 while locked -> stops it.
  * Single quick tap     -> brief clip; Hex discards it if silent.

State lives in $XDG_RUNTIME_DIR so it is per-session and survives across
the short-lived process invocations that Hyprland spawns.
"""

import fcntl
import json
import os
import subprocess
import sys
import time

HEX = "/usr/bin/hex"
HOLD_SECONDS = 0.30   # >= this counts as a hold, not a tap
DOUBLE_SECONDS = 0.35  # window for the second tap
COOLDOWN_SECONDS = 0.25  # ignore the second tap of a double-tap-to-stop

STATE_DIR = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hex-dictate")
STATE_FILE = os.path.join(STATE_DIR, "state.json")
LOCK_FILE = os.path.join(STATE_DIR, "state.lock")

DEFAULT_STATE = {
    "recording": False,
    "locked": False,
    "press_action": None,
    "press_ts": 0.0,
    "tap_pending": False,
    "tap_deadline": 0.0,
    "cooldown_until": 0.0,
}


def load():
    try:
        with open(STATE_FILE) as fh:
            state = json.load(fh)
    except (OSError, ValueError):
        return dict(DEFAULT_STATE)
    merged = dict(DEFAULT_STATE)
    merged.update(state)
    return merged


def save(state):
    tmp = STATE_FILE + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(state, fh)
    os.replace(tmp, STATE_FILE)


def hex_run(*args):
    try:
        subprocess.run(
            [HEX, "dictation", *args],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=3,
        )
    except (OSError, subprocess.SubprocessError):
        pass


def on_press(state, now):
    if now < state["cooldown_until"]:
        state["press_action"] = "ignored"
        return

    if state["locked"]:
        # A press while locked ends the hands-free recording.
        hex_run("stop")
        state["recording"] = False
        state["locked"] = False
        state["tap_pending"] = False
        state["press_action"] = "toggled_off"
        state["cooldown_until"] = now + COOLDOWN_SECONDS
        return

    if state["tap_pending"] and now <= state["tap_deadline"]:
        # Second tap inside the window: lock the recording on.
        state["tap_pending"] = False
        state["locked"] = True
        state["press_action"] = "locked"
        if not state["recording"]:
            hex_run("start")
            state["recording"] = True
        return

    # Ordinary press: begin recording; release decides hold vs tap.
    state["tap_pending"] = False
    if not state["recording"]:
        hex_run("start")
    state["recording"] = True
    state["press_action"] = "started"


def on_release(state, now):
    action = state["press_action"]
    state["press_action"] = None

    if action in ("locked", "toggled_off", "ignored", None):
        return

    if action == "started":
        held = now - state["press_ts"]
        if held >= HOLD_SECONDS:
            hex_run("stop")
            state["recording"] = False
        else:
            # Wait out the double-tap window before treating it as a lone tap.
            state["tap_pending"] = True
            state["tap_deadline"] = now + DOUBLE_SECONDS
            spawn_waiter(state["tap_deadline"])


def spawn_waiter(deadline):
    subprocess.Popen(
        [sys.executable, os.path.abspath(__file__), "wait", str(deadline)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def on_wait(state, now, deadline):
    if state["locked"]:
        return
    if state["tap_pending"] and now >= deadline:
        hex_run("stop")
        state["recording"] = False
        state["tap_pending"] = False
        state["cooldown_until"] = now + 0.2


def main():
    if len(sys.argv) < 2:
        print("usage: hex-dictate.py press|release", file=sys.stderr)
        return 2

    event = sys.argv[1]
    os.makedirs(STATE_DIR, exist_ok=True)

    with open(LOCK_FILE, "a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = load()
        now = time.time()

        if event == "press":
            state["press_ts"] = now
            on_press(state, now)
            save(state)
        elif event == "release":
            on_release(state, now)
            save(state)
        elif event == "wait":
            deadline = float(sys.argv[2]) if len(sys.argv) > 2 else now
            on_wait(state, now, deadline)
            save(state)
            if state["tap_pending"] and not state["locked"]:
                # Woke early (clock skew); reschedule for the remainder.
                spawn_waiter(state["tap_deadline"])
        else:
            print(f"unknown event: {event}", file=sys.stderr)
            return 2

    return 0


if __name__ == "__main__":
    sys.exit(main())
