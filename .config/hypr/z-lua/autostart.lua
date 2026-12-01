-- Converted from autostart.conf.

hl.on("hyprland.start", function()
    hl.exec_cmd("wl-clip-persist --clipboard regular")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-- The lid/monitor watcher runs as a systemd user service instead:
-- systemctl --user status omarchy-lid-monitor.service

-- Match the old `exec = ...` behavior: re-apply lid state on every config load.
hl.exec_cmd("~/.config/hypr/z-scripts/lid-switch.sh")
