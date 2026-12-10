-- Personal look and behavior overrides. Loaded after Omarchy defaults.

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = "fullscreen" })

-- Quick launch, then a long, car-like deceleration into the destination.
hl.curve("workspaceBrake", { type = "bezier", points = { { 0.08, 1 }, { 0.2, 1 } } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "workspaceBrake", style = "slide" })

hl.config({
  binds = {
    allow_workspace_cycles = true,
    pass_mouse_when_bound = false,
  },
})

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- Slight see-through windows everywhere: almost opaque when focused, a little
-- lighter when inactive. Terminals keep Omarchy's own 0.985/0.96 below, so
-- their background-opacity setting stays in charge.
-- Skipped while Appearance > Windows > Window Opacity is set to Opaque, so that
-- setting still means what it says.
local toggles = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/omarchy/toggles/hypr"
local function exists(path)
  local file = io.open(path, "r")
  if file then file:close() return true end
  return false
end
if not exists(toggles .. "/window-opaque.lua") then
  o.window(".*", { opacity = "0.99 0.95" })
  o.transparent_window({ tag = "terminal" })

  -- The z-likes slider controls the whole Herdr window, not each pane.
  local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
  local file = io.open(config_home .. "/herdr-app/data/z-likes-window-opacity.txt", "r")
  local opacity = 75
  if file then
    opacity = tonumber(file:read("*l")) or opacity
    file:close()
  end
  opacity = math.max(25, math.min(100, opacity))
  -- Match the four-point focus difference used by the general window rule.
  local focused = string.format("%.2f override", opacity / 100)
  local unfocused = string.format("%.2f override", (opacity - 4) / 100)
  o.window({ class = "^herdr-app$", title = "^Herdr · z-likes$" }, {
    opacity = focused .. " " .. unfocused .. " " .. focused,
    no_blur = true,
  })
end
