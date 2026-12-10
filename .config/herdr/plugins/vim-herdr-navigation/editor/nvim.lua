-- vim-herdr-navigation — Neovim side
--
-- Seamless <C-h/j/k/l> navigation between Neovim splits and herdr panes: move
-- between Neovim splits, and at a split edge hand off to herdr so focus crosses
-- into the neighbouring herdr pane. When not inside herdr it falls back to tmux
-- (if any) or plain wincmd, so a tmux setup keeps working.
--
-- Load it so it wins over other <C-h/j/k/l> mappings (e.g. vim-tmux-navigator).
-- The simplest reliable way is to drop it in your config's after/plugin dir:
--   cp editor/nvim.lua ~/.config/nvim/after/plugin/herdr_nav.lua
-- or source it from your config after plugins load:
--   dofile("/path/to/vim-herdr-navigation/editor/nvim.lua")

local function app_bin()
  if vim.fn.executable("herdr-app") == 1 then
    return "herdr-app"
  end
  local fallback = vim.fn.expand("~/.local/bin/herdr-app")
  if vim.fn.executable(fallback) == 1 then
    return fallback
  end
  return "herdr-app"
end

local function debug_log(message)
  local file = io.open("/tmp/herdr-nav.log", "a")
  if file then
    file:write(os.date("%H:%M:%S "), message, "\n")
    file:close()
  end
end

local function terminal_matches(listed, current)
  if not listed or not current or current == "" then
    return false
  end
  -- The app lists remote terminals machine-qualified ("machine/t7") while the
  -- pane's HC_TERMINAL_ID is the bare id ("t7").
  return listed == current or listed:sub(-(#current + 1)) == "/" .. current
end

local function nav(wincmd, dir)
  local prev = vim.api.nvim_get_current_win()
  vim.cmd("wincmd " .. wincmd)
  if vim.api.nvim_get_current_win() ~= prev then
    return -- moved within Neovim
  end
  -- At a split edge: cross into the surrounding multiplexer.
  if vim.env.HC_TERMINAL_ID and vim.env.HC_TERMINAL_ID ~= "" then
    -- The new app owns focus; don't let an unfocused editor move another pane.
    local bin = app_bin()
    local t0 = vim.uv.hrtime()
    local status = vim.fn.system({ bin, "status" })
    local t1 = vim.uv.hrtime()
    local ok, state = pcall(vim.json.decode, status)
    local listing = vim.fn.system({ bin, "ls" })
    local t2 = vim.uv.hrtime()
    local listed, tree = pcall(vim.json.decode, listing)
    debug_log(("dir=%s bin=%s status=%.0fms ls=%.0fms"):format(dir, bin, (t1 - t0) / 1e6, (t2 - t1) / 1e6))
    if ok and listed then
      for _, space in ipairs(tree.spaces or {}) do
        for _, tab in ipairs(space.tabs or {}) do
          for _, pane in ipairs(tab.terminals or {}) do
            if pane.pane == state.focused_pane and terminal_matches(pane.terminal, vim.env.HC_TERMINAL_ID) then
              local t3 = vim.uv.hrtime()
              vim.fn.system({ bin, "do", "pane.go", "--direction", dir })
              debug_log(("dir=%s pane.go=%.0fms"):format(dir, (vim.uv.hrtime() - t3) / 1e6))
              return
            end
          end
        end
      end
    end
  elseif vim.env.HERDR_PANE_ID and vim.env.HERDR_PANE_ID ~= "" then
    local herdr = vim.env.HERDR_BIN_PATH
    -- After an update HERDR_BIN_PATH can be "/usr/bin/herdr (deleted)".
    if herdr then
      herdr = herdr:gsub(" %(deleted%)$", "")
    end
    if herdr == nil or herdr == "" or vim.fn.executable(herdr) == 0 then
      herdr = "herdr"
    end
    vim.fn.system({ herdr, "pane", "zoom", "--current", "--off" })
    vim.fn.system({ herdr, "pane", "focus", "--direction", dir, "--current" })
  elseif vim.env.TMUX and vim.env.TMUX ~= "" then
    local tmux = { left = "Left", down = "Down", up = "Up", right = "Right" }
    pcall(vim.cmd, "TmuxNavigate" .. tmux[dir])
  end
end

local function map(lhs, wincmd, dir, desc)
  vim.keymap.set("n", lhs, function()
    nav(wincmd, dir)
  end, { silent = true, noremap = true, desc = desc })
end

map("<C-h>", "h", "left", "Navigate left (vim/herdr)")
map("<C-j>", "j", "down", "Navigate down (vim/herdr)")
map("<C-k>", "k", "up", "Navigate up (vim/herdr)")
map("<C-l>", "l", "right", "Navigate right (vim/herdr)")
