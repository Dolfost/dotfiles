hl.config({
	input = {
		kb_layout = "us,ua",
		kb_options = 'grp:win_space_toggle',
		repeat_rate = 50,
		repeat_delay = 150,
		numlock_by_default = true,

		follow_mouse = 1,

		sensitivity = 0.2,
		accel_profile = 'flat',
		scroll_factor = 1,

		touchpad = {
			disable_while_typing = true,
			natural_scroll = false,
			tap_to_click = true,
			scroll_factor = 1,
		},
	},

	gestures = {
		workspace_swipe_distance = 200,
		workspace_swipe_invert = true,
		workspace_swipe_touch = false,
		workspace_swipe_touch_invert = false,
		workspace_swipe_min_speed_to_force = false,
		workspace_swipe_cancel_ratio = 0.5,
		workspace_swipe_create_new = true,
		workspace_swipe_direction_lock = true,
		workspace_swipe_direction_lock_threshold = 10,
		workspace_swipe_forever = false,
		workspace_swipe_use_r = false,
		close_max_timeout = 1000,
	},

	cursor = {
		inactive_timeout = 3, -- seconds
		hide_on_key_press = true,
	}
})

hl.gesture({ fingers = 3, direction = "horizontal", scale = 1.5,   action = "workspace" })
hl.gesture({ fingers = 3, direction = "down",       mods  = "ALT", action = "close"     })

local l = 'SUPER + '

-- Keybind layers, kept relocatable between systems (macOS parity where
-- it exists):
--   SUPER + number         -> focus workspace (SHIFT: move window there)
--   SUPER + letter         -> toggle drawer   (SHIFT: move window there)
--   SUPER + CTRL + letter  -> launch apps
--   SUPER + Y              -> toggle waybar on focused monitor (SHIFT: all)
--   SUPER + Z              -> pedal mode menu (pedal-mode: desktop / app / game profile)
--   SUPER + SHIFT + B      -> refresh rate menu for the focused monitor (refresh_rate.sh)
--   SUPER + T              -> LAN chat overlay toggle (ALT: work Matrix; SHIFT: hide both now; hypr/overlay.lua)
--   SUPER + .              -> stickpile popup (modules/user/stickpile)
--   SUPER + H/J/K/L        -> focus in a direction (ALT: move the window)
--   SUPER + SHIFT + H/L    -> previous / next workspace
--   SUPER + CTRL + SHIFT + H/L -> focus previous / next monitor
--   SUPER + CTRL + ALT + H/L   -> move the window to the previous / next monitor
--   SUPER + Tab            -> previous workspace (CTRL: window switcher)
--   SUPER + U              -> urgent window, else the last focused one
--   SUPER + E              -> flip the split of the focused window (dwindle)
--   SUPER + = / -          -> zoom in / out around the cursor (BackSpace: reset)
--   SUPER + CTRL + ALT + M -> exit hyprland (double press to confirm)
--
-- macOS parity is positional: ⌘ sits where ALT sits on PC, so ⌘-chords
-- map to ALT-chords with the same physical keys:
--   ALT + SPACE           -> menu        (⌘ Space Spotlight)
--   ALT + SHIFT + 3/4/5   -> screenshots (⌘ ⇧ 3/4/5; 2: OCR a region)
--   CTRL + ALT + Q        -> lock        (⌃ ⌘ Q)
--   SUPER + SPACE         -> keyboard layout (Windows-like, xkb win_space_toggle)

-- window management
hl.bind(l..'Q',         hl.dsp.window.close())
hl.bind(l..'SHIFT + Q', hl.dsp.window.kill())
hl.bind(l..'CTRL + ALT + M', hl.dsp.exec_raw(SCRIPTS..'confirm_exit.sh'))
hl.bind(l..'SHIFT + F', hl.dsp.window.float({ action = 'toggle' }))
hl.bind(l..'P', hl.dsp.window.pseudo())
hl.bind(l..'E', hl.dsp.layout('togglesplit')) -- dwindle only
-- pin: window follows across workspaces; floats tiled windows first (pin only
-- works on floating), and re-tiles on unpin only if the pin floated it
local pin_floated = {}
hl.bind(l..'SHIFT + P', function()
	local win = hl.get_active_window()
	if not win then return end
	if win.pinned then
		hl.dispatch(hl.dsp.window.pin())
		if pin_floated[win.address] then
			pin_floated[win.address] = nil
			hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))
		end
	else
		if not win.floating then
			pin_floated[win.address] = true
			hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))
		end
		hl.dispatch(hl.dsp.window.pin())
	end
end)
hl.bind(l..'F', hl.dsp.window.fullscreen_state({ internal = 1, client = 2 }))
hl.bind(l..'R', hl.dsp.exec_raw(SCRIPTS..'resize_active.sh'))
hl.bind(l..'B',         hl.dsp.exec_raw(SCRIPTS..'hyprsunset.sh'))
hl.bind(l..'SHIFT + B', hl.dsp.exec_raw(SCRIPTS..'refresh_rate.sh'))
hl.bind(l..'I', hl.dsp.exec_raw(SCRIPTS..'caffeine.sh toggle')) -- inhibit idle
hl.bind(l..'D',         hl.dsp.exec_raw(SCRIPTS..'toggle_secondary_display.sh horizontal'))
hl.bind(l..'SHIFT + D', hl.dsp.exec_raw(SCRIPTS..'toggle_secondary_display.sh vertical'))
hl.bind(l..'G',         hl.dsp.exec_raw(SCRIPTS..'toggle_secondary_display.sh mirror'))
hl.bind(l..'Y',         hl.dsp.exec_raw(SCRIPTS..'waybar_output.sh toggle'))
hl.bind(l..'SHIFT + Y', hl.dsp.exec_raw('pkill -USR1 waybar')) -- every instance
hl.bind('ALT + SPACE', hl.dsp.exec_cmd(MENU))

-- notifications
hl.bind(l..'X',         hl.dsp.exec_raw('swaync-client --hide-all')) -- hide popups, keep history
hl.bind(l..'O',         hl.dsp.exec_raw('swaync-client --toggle-panel'))
hl.bind(l..'SHIFT + X', hl.dsp.exec_raw('swaync-client --close-all'))
hl.bind(l..'CTRL + X',  hl.dsp.exec_raw('swaync-client --toggle-dnd'))

-- apps
hl.bind('CTRL + ALT + Q', hl.dsp.exec_raw('hyprlock'))
hl.bind(l..'CTRL + T', hl.dsp.exec_cmd(TERMINAL))
hl.bind(l..'CTRL + E', hl.dsp.exec_cmd(FILE_MANAGER))
hl.bind(l..'CTRL + A', hl.dsp.exec_raw(TERMINAL..' -e pulsemixer'))
hl.bind(l..'CTRL + B', hl.dsp.exec_raw(TERMINAL..' -e sh -c "rfkill unblock bluetooth; exec bluetui"'))
hl.bind(l..'CTRL + W', hl.dsp.exec_raw(TERMINAL..' -e sh -c "rfkill unblock wlan; exec impala"'))
hl.bind(l..'CTRL + S', hl.dsp.exec_raw(TERMINAL..' -e btop'))
hl.bind(l..'CTRL + P', hl.dsp.exec_raw('hyprpicker -a'))
hl.bind(l..'CTRL + Z', hl.dsp.exec_raw(PDF_VIEWER))
hl.bind(l..'CTRL + H', hl.dsp.exec_cmd(MENU..' -m clipboard'))
hl.bind(l..'CTRL + Tab', hl.dsp.exec_cmd(MENU..' -m windows')) -- window switcher

-- screenshots (macOS ⌘ ⇧ 3/4/5: screen / region / window)
hl.bind('ALT + SHIFT + 3', hl.dsp.exec_raw(SCRIPTS..'screenshot.sh output '.. SCREENSHOTS_DIR))
hl.bind('ALT + SHIFT + 4', hl.dsp.exec_raw(SCRIPTS..'screenshot.sh region '.. SCREENSHOTS_DIR))
hl.bind('ALT + SHIFT + 5', hl.dsp.exec_raw(SCRIPTS..'screenshot.sh window '.. SCREENSHOTS_DIR))
hl.bind('ALT + SHIFT + 2', hl.dsp.exec_raw(SCRIPTS..'screenshot.sh ocr')) -- region's text to the clipboard
-- replay clips: the last minute / the last 10 minutes of the game's buffer
hl.bind('ALT + SHIFT + 6', hl.dsp.exec_raw(SCRIPTS..'replay_save.sh 1m'))
hl.bind('ALT + SHIFT + 7', hl.dsp.exec_raw(SCRIPTS..'replay_save.sh 10m'))

-- move focus
hl.bind(l..'H', hl.dsp.focus({ direction = 'l' }))
hl.bind(l..'L', hl.dsp.focus({ direction = 'r' }))
hl.bind(l..'K', hl.dsp.focus({ direction = 'u' }))
hl.bind(l..'J', hl.dsp.focus({ direction = 'd' }))
-- urgent window, else the last focused one (focus_on_activate is off)
hl.bind(l..'U', hl.dsp.focus({ urgent_or_last = true }))

-- move window
hl.bind(l..'ALT + H', hl.dsp.window.move({ direction = 'l' }))
hl.bind(l..'ALT + L', hl.dsp.window.move({ direction = 'r' }))
hl.bind(l..'ALT + K', hl.dsp.window.move({ direction = 'u' }))
hl.bind(l..'ALT + J', hl.dsp.window.move({ direction = 'd' }))

-- workspace navigation
hl.bind(l..'SHIFT + H', hl.dsp.focus({ workspace = 'e-1' }))
hl.bind(l..'SHIFT + L', hl.dsp.focus({ workspace = 'e+1' }))
hl.bind(l..'Tab',       hl.dsp.focus({ workspace = 'previous' }))
for i = 1, 9 do
	hl.bind(l..i,             hl.dsp.focus({ workspace = i }))
	hl.bind(l..'SHIFT + '..i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(l..'0',         hl.dsp.focus({ workspace = 10 }))
hl.bind(l..'SHIFT + 0', hl.dsp.window.move({ workspace = 10 }))

-- monitor focus
hl.bind(l..'CTRL + SHIFT + H', hl.dsp.focus({ monitor = '-1' }))
hl.bind(l..'CTRL + SHIFT + L', hl.dsp.focus({ monitor = '+1' }))
-- move window to the previous / next monitor
hl.bind(l..'CTRL + ALT + H', hl.dsp.window.move({ monitor = '-1' }))
hl.bind(l..'CTRL + ALT + L', hl.dsp.window.move({ monitor = '+1' }))

-- special workspaces (drawers), mnemonic letters
hl.bind(l..'S',         hl.dsp.workspace.toggle_special('magic')) -- Scratch
hl.bind(l..'SHIFT + S', hl.dsp.window.move({ workspace = 'special:magic' }))
hl.bind(l..'C',         hl.dsp.workspace.toggle_special('chat'))
hl.bind(l..'SHIFT + C', hl.dsp.window.move({ workspace = 'special:chat' }))
hl.bind(l..'N',         hl.dsp.workspace.toggle_special('notes'))
hl.bind(l..'SHIFT + N', hl.dsp.window.move({ workspace = 'special:notes' }))
hl.bind(l..'M',         hl.dsp.workspace.toggle_special('music'))
hl.bind(l..'SHIFT + M', hl.dsp.window.move({ workspace = 'special:music' }))
hl.bind(l..'W',         hl.dsp.workspace.toggle_special('work'))
hl.bind(l..'SHIFT + W', hl.dsp.window.move({ workspace = 'special:work' }))
hl.bind(l..'V',         hl.dsp.workspace.toggle_special('call')) -- Voice
hl.bind(l..'SHIFT + V', hl.dsp.window.move({ workspace = 'special:call' }))

-- Air raid list on demand: the bar widget's tooltip as a toggleable popup.
hl.bind(l..'A', hl.dsp.exec_raw(SCRIPTS..'air_raid.sh toggle'))

-- stickpile quick-search popup (modules/user/stickpile): a second
-- stickpile-desktop hands its command to the resident instance over D-Bus
-- and exits. It reads the focused window before the popup appears, so it
-- knows the chat app it copies for.
hl.bind(l..'period', hl.dsp.exec_cmd('stickpile-desktop'))

-- workspace scroll with mouse
hl.bind(l..'mouse_down', hl.dsp.focus({ workspace = 'e+1' }))
hl.bind(l..'mouse_up',   hl.dsp.focus({ workspace = 'e-1' }))

-- Move/resize windows with mouse drag
hl.bind(l..'mouse:272', hl.dsp.window.drag(),   { mouse = true })
hl.bind(l..'mouse:273', hl.dsp.window.resize(), { mouse = true })

-- zoom around the cursor (animated by zoomFactor in animations.lua)
local function zoom(mult)
	return function()
		local factor = mult and hl.get_config('cursor.zoom_factor') * mult or 1
		hl.config({ cursor = { zoom_factor = math.min(math.max(factor, 1), 10) } })
	end
end
hl.bind(l..'equal',     zoom(1.25),     { repeating = true })
hl.bind(l..'minus',     zoom(1 / 1.25), { repeating = true })
hl.bind(l..'BackSpace', zoom())

-- volume and screen brightness (repeating + locked). swayosd changes the
-- volume and shows it; plain wpctl where it is missing or its server is down
local function osd(args, fallback)
	return hl.dsp.exec_raw('command -v swayosd-client >/dev/null && swayosd-client '..args..' || '..fallback)
end
hl.bind('XF86AudioRaiseVolume',          osd('--output-volume +1 --max-volume 100', 'wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+'), { locked = true, repeating = true })
hl.bind('XF86AudioLowerVolume',          osd('--output-volume -1',                  'wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-'),      { locked = true, repeating = true })
hl.bind('XF86AudioMute',                 osd('--output-volume mute-toggle',         'wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle'),     { locked = true, repeating = true })
hl.bind('XF86AudioMicMute',              osd('--input-volume mute-toggle',          'wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle'),   { locked = true, repeating = true })
hl.bind('XF86MonBrightnessUp',           hl.dsp.exec_raw(SCRIPTS..'brightness.sh inc'),  { locked = true, repeating = true })
hl.bind('XF86MonBrightnessDown',         hl.dsp.exec_raw(SCRIPTS..'brightness.sh dec'),  { locked = true, repeating = true })
hl.bind('SHIFT + XF86MonBrightnessUp',   hl.dsp.exec_raw(SCRIPTS..'brightness.sh max'),  { locked = true })
hl.bind('SHIFT + XF86MonBrightnessDown', hl.dsp.exec_raw(SCRIPTS..'brightness.sh min'),  { locked = true })

-- media controls (locked)
hl.bind('XF86AudioNext',  hl.dsp.exec_raw('playerctl next'),       { locked = true })
hl.bind('XF86AudioPause', hl.dsp.exec_raw('playerctl play-pause'), { locked = true })
hl.bind('XF86AudioPlay',  hl.dsp.exec_raw('playerctl play-pause'), { locked = true })
hl.bind('XF86AudioPrev',  hl.dsp.exec_raw('playerctl previous'),   { locked = true })

-- Foot pedals. keyd turns each pedal into a Ctrl+Alt+Shift+Fn tap (see
-- nix/modules/system/pedal), one chord per pedal, which nothing else types.
-- `pedal-mode` (SUPER + Z opens its walker menu) picks what they mean:
--   desktop  the chords listed here are desktop actions
--   app      every chord reaches the focused window (REAPER switches amps on
--            them; it has to be focused)
--   game:*   keyd turns the pedals into plain held keys; nothing to bind here
-- The script keeps the mode in $XDG_RUNTIME_DIR/pedal-mode and calls
-- pedals_apply(mode) through `hyprctl eval`; a config reload re-reads the
-- file. Pedals not listed here pass through in every mode. Four pedals are
local pedal_actions = {
	[7] = hl.dsp.workspace.toggle_special('music'),
	[8] = hl.dsp.workspace.toggle_special('notes'),
}
local function pedal_chord(n) return 'CTRL + ALT + SHIFT + F'..n end
local pedals_bound = false
function pedals_apply(mode, quiet)
	local on = mode == 'desktop'
	if on ~= pedals_bound then
		for n, action in pairs(pedal_actions) do
			if on then hl.bind(pedal_chord(n), action) else hl.unbind(pedal_chord(n)) end
		end
		pedals_bound = on
	end
	if not quiet then
		hl.notification.create({ text = 'pedals: '..mode, duration = 1500 })
	end
end
hl.bind(l..'Z', hl.dsp.exec_raw('pedal-mode'))
local mode_file = io.open((os.getenv('XDG_RUNTIME_DIR') or '/tmp')..'/pedal-mode')
pedals_apply(mode_file and mode_file:read('*l') or 'desktop', true)
if mode_file then mode_file:close() end

load_local_config()
