#!/usr/bin/env bash
#  __  __                  _
# |  \/  | _____   _____  | |_ ___
# | |\/| |/ _ \ \ / / _ \ | __/ _ \
# | |  | | (_) \ V /  __/ | || (_) |
# |_|  |_|\___/ \_/ \___/  \__\___/
#
# Move every window on the active workspace to a slot on the focused monitor.
#
# Slots are per monitor (1-10): each monitor owns a block of ten workspace ids,
# recorded in Omarchy's monitor-workspaces state. Passing the slot straight to
# Hyprland would target another monitor's block, so resolve it here first.

set -euo pipefail

slot="${1:-}"
if [ -z "$slot" ]; then
  echo "Error: No target workspace slot provided" >&2
  exit 1
fi

state_file="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/monitor-workspaces"

focused_monitor=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' | head -n1)

block=""
if [ -n "$focused_monitor" ] && [ -r "$state_file" ]; then
  block=$(awk -F '\t' -v m="$focused_monitor" '$2 == m { print $1; exit }' "$state_file")
fi

if [ -z "$block" ]; then
  # No block recorded for this monitor yet; treat the slot as a global number.
  target_workspace="$slot"
else
  target_workspace=$(( block * 10 + slot ))
fi

current_workspace=$(hyprctl activewindow -j | jq -r '.workspace.id // empty')
if [ -z "$current_workspace" ]; then
  current_workspace=$(hyprctl activeworkspace -j | jq -r '.id // empty')
fi

if [ -n "$current_workspace" ] && [ "$current_workspace" != "$target_workspace" ]; then
  window_addresses=$(hyprctl clients -j | jq -r ".[] | select(.workspace.id == ${current_workspace}) | .address")
  for address in $window_addresses; do
    hyprctl dispatch "hl.dsp.window.move({ workspace = ${target_workspace}, follow = false, window = \"address:${address}\" })" >/dev/null
  done
fi

hyprctl dispatch "hl.dsp.focus({ workspace = $target_workspace })" >/dev/null
