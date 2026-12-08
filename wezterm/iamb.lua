-- The terminal of the work Matrix overlay (hypr/hypr/iamb.lua starts wezterm
-- with this file): the main config a size down and without the frame, plus
-- the notification.
--
-- iamb is told to notify with the terminal bell (nix/modules/user/work), and
-- the bell becomes the same popup the LAN chat raises on a screen other people
-- can see: it says "iamb" and nothing else (no room, no sender, no text),
-- leaves at the low-urgency timeout, replaces the one before it instead of
-- stacking, and is transient, so the notification history keeps nothing
-- either. None while the overlay has the focus.
local w = require 'wezterm'

local c = dofile(w.config_dir .. '/wezterm.lua')

c.font_size = 9
c.window_decorations = 'NONE' -- the main config's RESIZE frame draws a 1px border
c.audible_bell = 'Disabled'

w.on('bell', function(window)
	if window:is_focused() then return end
	w.background_child_process {
		'notify-send', '-a', 'iamb', '-u', 'low', '-e',
		'-h', 'string:x-canonical-private-synchronous:iamb', '--', 'iamb',
	}
end)

return c
