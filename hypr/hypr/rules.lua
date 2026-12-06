hl.layer_rule { -- disable outline around screenshots
	name = 'no-anim-for-selection',
	match = { namespace = 'selection' },
	no_anim = true,
}
hl.window_rule {
	name = 'telegram-to-chat',
	-- the class flipped org. -> com. in an AyuGram update; match both
	match = { class = '^(org|com)\\.ayugram\\.desktop$' },
	workspace = 'special:chat silent',
}
-- Without this, toggling the drawer on another monitor slides its windows
-- across the screen (windowsMove animates the reposition). The workspace-level
-- fade from the specialWorkspace animation still applies.
hl.window_rule {
	name = 'special-no-window-anim',
	match = { workspace = 's[true]' },
	no_anim = true,
}
hl.window_rule {
	name = 'special-transparent',
	match = { workspace = 's[true]' },
	-- keep this high: drawer windows blend with the dimmed background
	-- behind them, so low opacity reads as "dimmed text" in the drawer
	opacity = '1',
	-- xray would make the blur sample the wallpaper and hide the
	-- background workspace entirely; keep it off so the drawer is
	-- actually see-through to the workspace below.
	xray = false,
	rounding = 6,
}
hl.window_rule { -- but keep fullscreened drawer windows (videos) fully opaque
	name = 'special-fullscreen-opaque',
	match = { workspace = 's[true]', fullscreen = true },
	opacity = '1 override 1 override',
	rounding = 0,
}

-- The portal file picker (yazi in a wezterm window) floats centered.
hl.window_rule {
	name = 'termfilechooser-float',
	match = { class = '^termfilechooser$' },
	float = true,
	size = '80% 80%',
	center = true,
}

-- The stickpile quick-search popup (modules/user/stickpile) floats centered.
hl.window_rule {
	name = 'stickpile-popup',
	match = { class = '^io\\.github\\.dolfost\\.Stickpile$' },
	float = true,
	center = true,
}

-- The TUIs the waybar modules open on click (volume, bluetooth, network;
-- waybar/config.jsonc) are small dialogs, not something to tile.
hl.window_rule {
	name = 'bar-utilities-float',
	match = { class = '^bar-utility$' },
	float = true,
	size = '900 600',
	center = true,
}

-- satty, the Annotate button of screenshot.sh: a shot to draw on, not a
-- window to keep.
hl.window_rule {
	name = 'satty-float',
	match = { class = '^com\\.gabm\\.satty$' },
	float = true,
	size = '80% 80%',
	center = true,
}

-- Firefox Picture-in-Picture: a quarter-width 16:9 float in the bottom-right
-- corner that follows across workspaces and opens without taking the focus.
-- Unlike the popups below, it has its title already when it maps, so a plain
-- rule catches it.
hl.window_rule {
	name = 'firefox-pip',
	match = { class = '^firefox$', title = '^Picture-in-Picture$' },
	float = true,
	pin = true,
	no_initial_focus = true,
	size = 'monitor_w*0.25 monitor_w*0.25*9/16',
	move = 'monitor_w-window_w-16 monitor_h-window_h-16',
}

local firefox_popups = {
	-- fake fullscreen: the page thinks it is fullscreen, the window stays a float
	{ title = 'Google Accounts', w = 500, h = 700, fake_fullscreen = true },
	-- every extension popout window is titled "Extension: (<name>) - ..."
	{ title = 'Extension: (', w = 420, h = 680 },
}
-- A real popup sets its title right after mapping; the main window's title
-- changes with every tab, and a "Google Accounts" sign-in tab would otherwise
-- float the whole browser. So only windows opened in the last few seconds
-- qualify.
local popup_floated = {}
local opened_at = {}
hl.on('window.open', function(win)
	if win.class == 'firefox' then opened_at[win.address] = os.time() end
end)
hl.on('window.title', function(win)
	if win.class ~= 'firefox' or win.floating or popup_floated[win.address] then return end
	if not opened_at[win.address] or os.time() - opened_at[win.address] > 5 then return end
	for _, popup in ipairs(firefox_popups) do
		if win.title:find(popup.title, 1, true) then
			popup_floated[win.address] = true
			local target = 'address:' .. win.address
			hl.dispatch(hl.dsp.window.float({ action = 'enable', window = target }))
			hl.dispatch(hl.dsp.window.resize({ x = popup.w, y = popup.h, exact = true, window = target }))
			hl.dispatch(hl.dsp.window.center({ window = target }))
			if popup.fake_fullscreen then
				hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = target }))
			end
			return
		end
	end
end)
hl.on('window.close', function(win)
	popup_floated[win.address] = nil
	opened_at[win.address] = nil
end)

hl.workspace_rule { workspace = 'special:chat', layout = 'master' }

-- Inset the scratchpad drawers so the workspace behind stays visible around
-- them.
hl.workspace_rule { workspace = 's[true]', gaps_out = 12, gaps_in = 4 }

-- The keyring unlock prompt delays Element's window past the exec-time
-- workspace assignment in autostart, so pin it by class instead. The class
-- was "element" before it became the desktop entry's name.
hl.window_rule {
	name = 'element-to-work',
	match = { class = '^element(-desktop)?$' },
	workspace = 'special:work silent',
}

-- Notes drawer is Obsidian-only; Feishin gets its own music drawer. Pinned
-- by class so late-spawning windows land right regardless of exec-time
-- assignment.
hl.window_rule {
	name = 'obsidian-to-notes',
	-- md.Obsidian in older builds
	match = { class = '^md\\.(obsidian\\.)?Obsidian$' },
	workspace = 'special:notes silent',
}
hl.window_rule {
	name = 'feishin-to-music',
	match = { class = '^feishin$' },
	workspace = 'special:music silent',
}

-- Pin Discord windows to the chat drawer by class, like Telegram above.
hl.window_rule {
	name = 'discord-to-chat',
	match = { class = '^discord$' },
	workspace = 'special:chat silent',
}

-- Popped-out Discord calls get their own full-screen drawer: no gaps, no
-- rounding, fully opaque. Must come after the generic special-workspace rules
-- so its overrides win.
hl.window_rule {
	name = 'discord-popout-to-call',
	match = { class = '^discord$', title = '^Discord Popout$' },
	workspace = 'special:call',
	opacity = '1 override 1 override',
	rounding = 0,
}
hl.workspace_rule { workspace = 'special:call', gaps_out = 0, gaps_in = 0 }

-- The in-game Steam overlay in Big Picture is painted inside the BPM window
-- and shipped to the game from there. A fullscreen game fully occludes BPM, so
-- Hyprland stops its frame callbacks and the overlay drops to a slideshow
-- (sound keeps up, picture lags seconds behind). Keep BPM rendering while
-- hidden; misc.render_unfocused_fps sets how smooth the overlay is. Scoped to
-- the BPM title on purpose: matching all steam windows broke the BPM overlay
-- and didn't help the desktop-mode one (host window unknown).
hl.window_rule {
	name = 'bigpicture-render-occluded',
	match = { class = '^steam$', title = '^Steam Big Picture Mode$' },
	render_unfocused = true,
}
-- Same for the desktop-mode main window, which hosts the desktop overlay. Only
-- effective while the window sits on a *visible* workspace (e.g. moved behind
-- the game, the BPM geometry) - on hidden ws7 the rule can't tick it
-- (hyprwm/Hyprland#12463). Scoped to the exact title: matching all steam
-- windows (helpers like VRStream) broke the BPM overlay.
hl.window_rule {
	name = 'steam-desktop-render-occluded',
	match = { class = '^steam$', title = '^Steam$' },
	render_unfocused = true,
}
