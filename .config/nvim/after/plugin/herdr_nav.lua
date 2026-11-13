-- Load the herdr navigation helper last, so nothing overrides it.
local function load()
  dofile(vim.fn.expand '~/.config/herdr/plugins/vim-herdr-navigation/editor/nvim.lua')
end

load()

-- LazyVim installs its own <C-h/j/k/l> window mappings on VeryLazy, which is
-- after after/plugin. Re-apply ours afterwards so the herdr handoff wins.
vim.api.nvim_create_autocmd("User", { pattern = "VeryLazy", callback = load })
