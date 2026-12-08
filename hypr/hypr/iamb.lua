-- Work Matrix overlay (SUPER + ALT + T): `iamb` (nix/modules/user/work) as a
-- corner overlay (hypr/overlay.lua), bottom right, so it and the LAN chat can
-- be up together. A little larger than the LAN chat: iamb shows a room list
-- beside the messages.
--
-- New messages raise a bare "iamb" popup and nothing else (wezterm/iamb.lua),
-- and only once iamb is running: nothing starts it but this key.
local iamb = require('hypr.overlay') {
	class = 'iamb',
	size = { 600, 400 },
	corner = 'bottom',
	key = 'SUPER + ALT + T',
	spawn = "sh -c 'command -v iamb >/dev/null"
		.. " && exec wezterm --config-file \"$HOME/.config/wezterm/iamb.lua\""
		.. " start --class iamb -- iamb"
		.. " || notify-send iamb \"not installed on this host\"'",
}

iamb_toggle, iamb_hide = iamb.toggle, iamb.hide
