-- LAN chat overlay (SUPER + T): `lchat` (nix/modules/system/ssh-chat) as a
-- corner overlay (hypr/overlay.lua), top right.
--
-- Keys inside the chat are the server's (replies, copying a message, showing
-- an image: see nix/modules/system/ssh-chat) and the terminal's (Ctrl+V,
-- wezterm/lchat.lua).
local lchat = require('hypr.overlay') {
	class = 'lchat',
	size = { 520, 320 },
	key = 'SUPER + T',
	spawn = "sh -c 'command -v lchat >/dev/null"
		-- Its own config file: the main one with the overlay's looks and a
		-- Ctrl+V that sends images (wezterm/lchat.lua).
		.. " && exec wezterm --config-file \"$HOME/.config/wezterm/lchat.lua\""
		.. " start --class lchat -- lchat"
		.. " || notify-send lchat \"not installed on this host\"'",
}

lchat_toggle, lchat_hide = lchat.toggle, lchat.hide
