-- Personal monitor overrides. Loaded after Omarchy defaults.
-- Machine profile is intentionally NOT selected in the repo, so a fresh
-- install starts with Omarchy defaults. Uncomment one line locally:
--   require("hypr.z-lua.monitor-profiles.archNemisis")
--   require("hypr.z-lua.monitor-profiles.surface")
--   require("hypr.z-lua.monitor-profiles.fishTank")

local omarchy_monitor_scale = 1.25

hl.env("GDK_SCALE", "1")
