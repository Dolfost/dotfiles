{ config, ... }: {
	home-manager.users.${config.dotfiles.user}.dotfiles = {
		# Home region for the air raid widget.
		hyprland.airRaidRegion = "м. Київ";

		# This machine's input devices: the external mouse a notch slower than the
		# shared input defaults, the touchpad faster and adaptive - flat accel
		# feels sluggish on a pad, and input.touchpad has no accel/sensitivity
		# overrides, so per-device by exact name.
		hyprland.localConfig = ''
			hl.monitor({
				output = "eDP-1", mode = "1920x1080@165",
				position = "0x0", scale = 1
			})
			-- auto-right, not a fixed 3000x0: that left a 1080 px gap the cursor
			-- could not cross whenever the ViewSonic between them was unplugged.
			hl.monitor({
				output = "HDMI-A-3", mode = "1920x1080@60",
				position = "auto-right", scale = 1
			})
			-- The portable ViewSonic stands on its side, on USB-C; matched by
			-- description because the DP-n name depends on the port.
			hl.monitor({
				output = "desc:ViewSonic Corporation VA1655-FHD WMM231740270",
				mode = "preferred", position = "1920x0", scale = 1,
				transform = 3,
			})
			-- Dwindle splits a wide window side by side, so a tall screen never
			-- gets past two rows. Scrolling downwards stacks full-width rows
			-- instead, four to a screen; scrolling is used nowhere else, so the
			-- global row height is this monitor's alone.
			hl.workspace_rule({
				workspace = "m[desc:ViewSonic Corporation VA1655-FHD WMM231740270]",
				layout = "scrolling", layout_opts = { direction = "down" },
			})
			hl.config({ scrolling = { column_width = 0.25 } })
			hl.device({
				name = "logitech-g102-lightsync-gaming-mouse",
				sensitivity = -0.3,
			})
			hl.device({
				name = "elan06fa:00-04f3:327e-touchpad",
				sensitivity = 0.25,
				accel_profile = "adaptive",
			})
		'';
	};
}
