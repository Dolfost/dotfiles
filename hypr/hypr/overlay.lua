-- Chat overlays: a terminal program in a small pinned float tucked into a
-- corner of the screen, dressed to pass for a piece of the terminal
-- underneath rather than a chat app: no shadow, no border, translucent, the
-- terminal font a size down, instant show/hide. hypr/lchat.lua and
-- hypr/iamb.lua each make one.
--
-- One key cycles: absent -> spawn, hidden -> show on the focused monitor and
-- focus, visible but unfocused -> focus, focused -> hide. Hidden means parked
-- on a special workspace that nothing ever opens, so the session (and the
-- scrollback, which the main wezterm config turns off) survives.
--
-- SUPER + SHIFT + T hides every overlay from any state in one press: the
-- cycle above takes two when one is visible but something else has the focus.
local MARGIN_X, MARGIN_Y = 16, 44 -- y clears the bar

local classes = {} -- class -> true, for every overlay made
local hiders = {}

local function target(win) return 'address:' .. win.address end

-- o.class:  the window class the terminal is started with
-- o.size:   { width, height }
-- o.corner: 'top' (default) or 'bottom', both on the right
-- o.spawn:  shell command that starts it
-- o.key:    the cycle key
-- Returns { toggle = fn, hide = fn }.
local function overlay(o)
	local CLASS = o.class
	local PARK = 'special:' .. CLASS
	local W, H = o.size[1], o.size[2]
	classes[CLASS] = true

	hl.window_rule {
		name = CLASS .. '-overlay',
		match = { class = '^' .. CLASS .. '$' },
		float = true,
		pin = true,
		size = W .. ' ' .. H,
		opacity = '0.6 0.45',
		no_shadow = true,
		no_dim = true,
		no_anim = true,
		rounding = 4,
	}

	local function place(win, mon)
		hl.dispatch(hl.dsp.window.move({
			x = mon.x + mon.width - W - MARGIN_X,
			y = o.corner == 'bottom' and mon.y + mon.height - H - MARGIN_X or mon.y + MARGIN_Y,
			window = target(win),
		}))
	end

	hl.on('window.open', function(win)
		if win.class ~= CLASS then return end
		place(win, win.monitor or hl.get_active_monitor())
	end)

	-- Park the window. `here` is the workspace it leaves: if the overlay had
	-- the focus, the focus goes back to that workspace's previous window.
	local function park(win, here)
		local t = target(win)
		local focused = win.active
		if win.pinned then hl.dispatch(hl.dsp.window.pin({ window = t })) end -- pinned refuses to move
		hl.dispatch(hl.dsp.window.move({ workspace = PARK, window = t, silent = true }))
		if not focused then return end
		-- silent keeps focus on the parked window; give it back, but never to
		-- another overlay: it may be parked too, and focusing it opens its lot
		local back = here.last_window
		if back and back.address ~= win.address and not classes[back.class] then
			hl.dispatch(hl.dsp.focus({ window = target(back) }))
		end
	end

	local function hide()
		local win = hl.get_windows({ class = CLASS })[1]
		if not win or (win.workspace and win.workspace.name == PARK) then return end
		park(win, hl.get_active_special_workspace() or hl.get_active_workspace())
	end

	local function toggle()
		local win = hl.get_windows({ class = CLASS })[1]
		if not win then return hl.exec_cmd(o.spawn) end
		local t = target(win)
		local mon = hl.get_active_monitor()
		-- An open drawer counts as "here": the overlay joins it as a plain
		-- float, so focusing it does not collapse the drawer, and hiding returns
		-- focus to a drawer window. Pinned only on regular workspaces.
		local drawer = hl.get_active_special_workspace()
		if drawer and drawer.name == PARK then -- the lot itself got opened (e.g. an urgent focus): fold it
			hl.dispatch(hl.dsp.workspace.toggle_special(PARK:sub(#"special:" + 1)))
			drawer = nil
		end
		local here = drawer or hl.get_active_workspace()
		local shown = win.workspace ~= nil and win.monitor ~= nil and win.monitor.id == mon.id
			and (win.workspace.id == here.id
				or (not drawer and win.pinned and not win.workspace.special))
		if not shown then
			if win.pinned then hl.dispatch(hl.dsp.window.pin({ window = t })) end -- pinned refuses to move
			hl.dispatch(hl.dsp.window.move({ workspace = here.name, window = t }))
			if not drawer then hl.dispatch(hl.dsp.window.pin({ window = t })) end
			place(win, mon)
			hl.dispatch(hl.dsp.focus({ window = t }))
		elseif win.active then
			park(win, here)
		else
			hl.dispatch(hl.dsp.focus({ window = t }))
		end
	end

	hiders[#hiders + 1] = hide
	hl.bind(o.key, toggle)
	return { toggle = toggle, hide = hide }
end

hl.bind('SUPER + SHIFT + T', function()
	for _, hide in ipairs(hiders) do hide() end
end)

return overlay
