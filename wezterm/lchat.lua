-- The terminal of the LAN chat overlay (hypr/hypr/lchat.lua starts wezterm
-- with this file): the main config a size down, with a scrollback (the main
-- one has none) and without the frame, plus one key.
--
-- Ctrl+V sends the clipboard's image to the chat (lchat-paste,
-- nix/modules/system/ssh-chat) and pastes text when there is none; an image
-- cannot be pasted into a terminal as such. stickpile presses Ctrl+V in this
-- window after a pick (its class is not a terminal's, so it gets the plain
-- shortcut), which is how a sticker lands in the chat.
local w = require 'wezterm'

local c = dofile(w.config_dir .. '/wezterm.lua')

c.scrollback_lines = 5000
c.font_size = 9
c.window_decorations = 'NONE' -- the main config's RESIZE frame draws a 1px border

local paste = w.action_callback(function(window, pane)
	-- pcall: no lchat-paste on a host without the chat, and then this is
	-- still a paste key. It exits with 1 when the clipboard holds no image.
	local ok, sent = pcall(w.run_child_process, { 'lchat-paste' })
	if not (ok and sent) then
		window:perform_action(w.action.PasteFrom 'Clipboard', pane)
	end
end)

c.keys = {
	{ key = 'v', mods = 'CTRL', action = paste },
	{ key = 'v', mods = 'CTRL|SHIFT', action = paste },
}

return c
