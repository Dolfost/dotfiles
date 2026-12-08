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

-- Hidden overlays. `parked` holds the ones hidden since the last reload, as
-- the workspace of a window moved a moment ago in the same key press may not
-- have caught up; the workspace name covers the ones hidden before it.
local parked = {}
local function is_parked(w)
	return parked[w.address]
		or (classes[w.class] and w.workspace ~= nil and w.workspace.name == 'special:' .. w.class)
end

-- The open drawer, if any. An overlay's lot is not one: it got opened by an
-- urgent focus or by a parked window that kept the focus, and is folded.
local function fold_lot()
	local sp = hl.get_active_special_workspace()
	local name = sp and sp.name:match('^special:(.+)$')
	if not name or not classes[name] then return sp end
	hl.dispatch(hl.dsp.workspace.toggle_special(name))
	return nil
end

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

	-- Park the window. `here` is the workspace it leaves. If the overlay had
	-- the focus, the focus first goes to the window used last among those still
	-- on screen here: a parked overlay that keeps the focus opens its lot and
	-- cannot be cycled. Not `here.last_window`: with two overlays up that can
	-- be the other one, already parked by the hide-all key.
	local function park(win, here)
		local t = target(win)
		local back
		if win.active then
			for _, w in ipairs(hl.get_windows()) do
				local ws = w.workspace
				local on_screen = ws and not is_parked(w) and (ws.id == here.id
					or (not here.special and w.pinned and not ws.special
						and w.monitor and here.monitor and w.monitor.id == here.monitor.id))
				if on_screen and w.address ~= win.address
					and (not back or w.focus_history_id < back.focus_history_id) then
					back = w
				end
			end
			if back then hl.dispatch(hl.dsp.focus({ window = target(back) })) end
		end
		if win.pinned then hl.dispatch(hl.dsp.window.pin({ window = t })) end -- pinned refuses to move
		hl.dispatch(hl.dsp.window.move({ workspace = PARK, window = t, silent = true }))
		parked[win.address] = true
		if not here.special then return fold_lot() end -- nothing else to focus: the lot opened with it
		-- Out of a drawer the move is not silent: the lot opens in the drawer's
		-- place. Open the drawer again, which closes the lot.
		local sp = hl.get_active_special_workspace()
		if sp and sp.id == here.id then return end
		hl.dispatch(hl.dsp.workspace.toggle_special(here.name:match('^special:(.+)$')))
		if back then hl.dispatch(hl.dsp.focus({ window = target(back) })) end
	end

	local function hide()
		local win = hl.get_windows({ class = CLASS })[1]
		if not win or (win.workspace and win.workspace.name == PARK) then return end
		park(win, fold_lot() or hl.get_active_workspace())
	end

	local function toggle()
		local win = hl.get_windows({ class = CLASS })[1]
		if not win then return hl.exec_cmd(o.spawn) end
		local t = target(win)
		local mon = hl.get_active_monitor()
		-- An open drawer counts as "here": the overlay joins it as a plain
		-- float, so focusing it does not collapse the drawer, and hiding returns
		-- focus to a drawer window. Pinned only on regular workspaces.
		local drawer = fold_lot()
		local here = drawer or hl.get_active_workspace()
		local shown = win.workspace ~= nil and win.monitor ~= nil and win.monitor.id == mon.id
			and (win.workspace.id == here.id
				or (not drawer and win.pinned and not win.workspace.special))
		if not shown then
			parked[win.address] = nil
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
