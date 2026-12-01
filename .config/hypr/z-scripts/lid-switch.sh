#!/bin/bash
# Lid switch handler for Hyprland.
#
# Closing the lid with no external monitor suspends the machine. In every other
# case the display state is left to Omarchy's clamshell helper, which knows the
# configured internal-monitor scale and connector name (no hardcoded eDP-1 or
# scale here, so a monitor change or an Omarchy update does not break it).

if omarchy-hw-laptop-closed && ! omarchy-hw-external-monitors; then
    systemctl suspend
else
    omarchy-hyprland-monitor-clamshell
fi
