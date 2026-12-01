#!/bin/bash
# Suspend when the laptop lid is closed, the last external display is gone and
# the machine is on battery. Started by omarchy-lid-monitor.service
# (systemd --user), which restarts it if it ever exits, so it no longer depends
# on Hyprland's autostart surviving config reloads or restarts.
#
# A monitor that powers off drops its HPD line, so it looks exactly like an
# unplugged cable in DRM and cannot be told apart by display state alone. The
# power source is the tie-breaker: at a desk (monitor off) the laptop is on AC,
# while a laptop heading into a bag is on battery.
#
# The LID_MONITOR_* variables exist so the decision logic can be exercised
# without unplugging a monitor, cutting power or suspending the machine.

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
log_file="$state_dir/lid-monitor.log"
mkdir -p "$state_dir"

POLL="${LID_MONITOR_POLL:-2}"
EXTERNAL_CMD="${LID_MONITOR_EXTERNAL_CMD:-omarchy-hw-external-monitors}"
LID_CMD="${LID_MONITOR_LID_CMD:-omarchy-hw-laptop-closed}"
AC_CMD="${LID_MONITOR_AC_CMD:-}"
SUSPEND_CMD="${LID_MONITOR_SUSPEND_CMD:-systemctl suspend}"
POWER_SUPPLY_PATH="${LID_MONITOR_POWER_SUPPLY_PATH:-/sys/class/power_supply}"

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$log_file"; }

# Physical monitor connection and lid state, both Omarchy helpers so this keeps
# working the same way Omarchy's own clamshell logic does.
external_connected() { bash -c "$EXTERNAL_CMD"; }
lid_closed() { bash -c "$LID_CMD"; }

# On AC when any Mains supply reports online, the same rule Omarchy's battery
# status uses. LID_MONITOR_AC_CMD overrides the check for tests.
ac_online() {
    local supply
    if [[ -n $AC_CMD ]]; then
        bash -c "$AC_CMD"
        return
    fi
    for supply in "$POWER_SUPPLY_PATH"/*; do
        [[ -r $supply/type && -r $supply/online ]] || continue
        [[ $(<"$supply/type") == "Mains" ]] || continue
        [[ $(<"$supply/online") == "1" ]] && return 0
    done
    return 1
}

prev_ext=""
prev_ac=""
seen=0

while :; do
    if external_connected; then current_ext=1; else current_ext=0; fi
    if ac_online; then current_ac=1; else current_ac=0; fi

    if (( !seen )); then
        seen=1
        prev_ext=$current_ext
        prev_ac=$current_ac
        log "watching: external=$current_ext ac=$current_ac lid_closed=$(lid_closed && echo yes || echo no)"
        sleep "$POLL"
        continue
    fi

    if (( current_ext != prev_ext || current_ac != prev_ac )); then
        log "external=$prev_ext->$current_ext ac=$prev_ac->$current_ac (lid_closed=$(lid_closed && echo yes || echo no))"

        # Only a transition counts, so resuming from sleep with the lid still
        # closed does not immediately suspend again. Going on battery is part of
        # the trigger so turning a monitor off at a desk (still on AC) stays up,
        # while unplugging the monitor and/or power for a trip still suspends.
        if (( current_ext == 0 && current_ac == 0 )) && lid_closed; then
            sleep "$POLL"
            if ! external_connected && ! ac_online && lid_closed; then
                log "lid closed, no external monitor, on battery: suspending"
                bash -c "$SUSPEND_CMD"
                sleep 10
            else
                log "monitor or power came back, or lid opened: not suspending"
            fi
        fi

        prev_ext=$current_ext
        prev_ac=$current_ac
    fi

    sleep "$POLL"
done
