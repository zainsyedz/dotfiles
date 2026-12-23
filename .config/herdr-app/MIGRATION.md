# Legacy Herdr migration

Source: `~/.config/herdr/config.toml`. Personal layout: `z-likes` (originally `migrated`, cloned from `main`). Original TOML and popup scripts are unchanged.

## Keys (only in the `z-likes` layout)

Press Ctrl+S, release, then:

| Key | Action |
| --- | --- |
| w | Native picker, including other machines |
| [ | Copy mode for the focused terminal (vendored `willfish/herdr-copy-mode`, MIT) |
| Tab | fzf picker for local and remote spaces, labeled by machine (45% × 50%) |
| Shift+Tab | fzf picker for agents on local and remote machines, including sub-agents; focuses its pane, or peeks a sub-agent without one (45% × 50%) |
| Ctrl+N | Create a named local space in the current folder (20% × 10%) |
| l | lazygit in the active terminal's folder, on its machine (95% × 95%) |
| c | New tab in the focused space |
| n / p | Next / previous tab |
| 1–9 | Jump to tab 1–9 |
| s | Settings |
| o | Window opacity slider |
| z | Zoom the focused pane |
| x | Close the focused pane |
| b | Toggle the sidebar |
| ? | Help |
| q | Minimize the window (terminals keep running) |
| Shift+Q | Close the top dialog/popup overlay (e.g. peek), leaving terminals and tabs running |
| v or % | Split right |
| - or " | Split down |
| h / j / k | Focus left / down / up |
| Esc | Cancel prefix |
| Ctrl+S | Forward Ctrl+S to the terminal |

Ctrl+H/J/K/L navigates panes, forwarding to Vim/Neovim when it is the foreground program. As before, this takes these chords away from shell editing (including clear-screen and kill-line). The existing Neovim helper at `~/.config/herdr/plugins/vim-herdr-navigation/editor/nvim.lua` was extended for the new app, preserving old Herdr and tmux fallback. Restart/source that helper in existing Neovim sessions. The editor handoff is configured on this computer only; remote editors need their own integration.

Ctrl+S then Shift+Q closes the top dialog or popup overlay (`overlay.close`), including the peek opened by clicking a sub-agent such as `main` under `moitribe`; it leaves terminals and tabs running. Inside a peek, `q` and `Esc` belong to the peeked terminal program. Clicking ✕ in the peek's top bar also closes just the peek; ↗ keep opens it as a pane/tab instead.

The prefix listens immediately. Its help popup only becomes visible if no follow-up key is pressed for two seconds. Only the bindings above are ported; unspecified legacy default prefix bindings are not implicitly imported. All existing new-app shortcuts remain. On other layouts the migrated shortcuts do not intercept typing.

## Settings

- Pane borders retained; pane gaps, corner rounding and the enclosing work-area gap removed in the personal layout.
- **Window opacity (z-likes)** opens a 25–100% slider for focused opacity (default 75%). Hyprland applies it to the whole window on release and drops opacity by 4 percentage points when unfocused. Background blur is disabled for this layout. Omarchy's global Opaque mode takes precedence.
- Agent list uses priority sorting (`agents.sort`), managed by the controller mod.
- Sounds were already enabled in `settings.json` and remain enabled.
- Shipped pane headers retain program/agent information. Exact old border-label and symbols-only status presentation is not reproduced.
- `ui.toast.delivery = "system"`: no documented equivalent. The new app's normal notifications remain; no custom system-notification bridge was installed.
- `theme.name = "terminal"`, `auto_switch = false`: the new app owns its terminal colors and cannot inherit its host terminal's palette. No replacement palette or appearance was guessed; its existing look is retained.
- `onboarding`, `switch_ascii_input_source_in_prefix` and `pane_history` have no corresponding documented setting; no unsupported JSON fields were written.

## Files and recovery

- `keys.json`: bindings scoped to `layout:z-likes`.
- `layouts/z-likes.json`, `layouts/z-likes.svg`: personal layout and preview.
- `mods/migrated-keys/`: prefix, navigation and popup lifecycle controller. Its layout block is 1 logical pixel tall so commands reach a shown copy.
- `mods/copy-mode/`: Vim-style copy mode for the focused terminal, opened by Ctrl+S `[`. Move with `h/j/k/l` or arrows, select with `v`/`V`, copy with `y`/Enter, cancel with `q`/Esc, search with `/`; also supports word/paragraph motions and text objects. MIT, vendored from `willfish/herdr-copy-mode` at `3cacfbc`.
- `scripts/switch-workspace`, `scripts/switch-agent`, `scripts/new-workspace`: new-app replacements, invoked through bash, not the legacy CLI.
- Backup: `migration-backup-20261031-001708/` contains the original keys, settings and Neovim helper.

Switch back with `herdr-app do layout.switch --name main` (or Ctrl+Shift+L). Migrated bindings then stop intercepting keys. The original TOML was not removed.

Validation: `herdr-app check` passed; app status reported no errors; checked the running layout screenshot; bash and Lua syntax checks passed. Mocked tests covered prefix dispatch (including shifted keys), popup construction, remote Git launch arguments and terminal ownership cleanup. Interactive key handling, fzf, lazygit and live Vim boundary crossing were not automated on the real display.
