require 'core.vimOptions'
require 'core.keyMaps'
require 'core.extensionRecog'
require 'core.diagnostic'

-- Route yanks to the attached terminal's clipboard (OSC 52) and the remote
-- Wayland/tmux clipboard when Neovim runs inside SSH, tmux or Herdr.
require('config.remote_clipboard').setup()
