# Hyprland userland: bar, launcher, notifications.
{ osConfig ? { }, config, lib, pkgs, inputs, ... }:

let
	link = config.lib.dotfiles.link;

	# waybar ships its own waybar.service; it is dropped from the package. The
	# bar here runs as waybar@<output> (below), and the stock unit only ever
	# launched a second, unmanaged bar when someone typed
	# `systemctl --user restart waybar`.
	apps = {
		inherit (pkgs) walker;
		swaync = pkgs.swaynotificationcenter;
		waybar = pkgs.symlinkJoin {
			name = "waybar-${pkgs.waybar.version}";
			paths = [ pkgs.waybar ];
			postBuild = "rm -rf $out/share/systemd $out/lib/systemd";
		};
	};

	# Everything the binds and scripts shell out to.
	tools = with pkgs; [
		hyprshot grim slurp # screenshots
		satty # the Annotate button of screenshot.sh
		(tesseract.override { enableLanguages = [ "eng" "ukr" ]; }) # screenshot.sh ocr; the two typed layouts
		wl-clipboard imagemagick # clipboard history (elephant's provider shells out to these)
		hyprpicker hyprshutdown
		jq libnotify # scripts: hyprctl parsing, notify-send
		playerctl brightnessctl # media keys, laptop backlight
		ddcutil # brightness.sh; i2c access comes from the openrgb host module
		yazi pulsemixer bluetui impala # bound TUIs
	];

	cfg = config.dotfiles.hyprland;
in
{
	options.dotfiles.hyprland = {
		enable = lib.mkOption {
			type = lib.types.bool;
			default = osConfig.programs.hyprland.enable or false;
			description = "Hyprland userland + config links. Follows the host's Hyprland on NixOS.";
		};

		localConfig = lib.mkOption {
			type = lib.types.lines;
			default = "";
			example = ''hl.monitor({ output = "DP-1", mode = "preferred" })'';
			description = "Machine-specific Lua run by load_local_config() after the shared hyprland.lua.";
		};

		secondaryDisplay = lib.mkOption {
			type = lib.types.lines;
			default = "";
			example = ''
				SECONDARY_MONITOR="HDMI-A-2"
				horizontal_args="mode='preferred', position='auto', disabled=false"
			'';
			description = ''
				Shell fragment sourced by toggle_secondary_display.sh: sets
				SECONDARY_MONITOR and <orientation>_args (horizontal, vertical,
				mirror) with hl.monitor args for this machine. Empty means the
				host has no toggleable secondary display.
			'';
		};

		airRaidRegion = lib.mkOption {
			type = lib.types.str;
			default = "";
			example = "Харківська область";
			description = ''
				Home region for the waybar air raid module (air_raid.sh): its siren
				turns the pill red and fires a critical notification. Must match the
				feed's naming exactly: "<Name> область", "м. Київ". Empty means the
				module only shows the nationwide count.
			'';
		};
	};

	config = lib.mkIf cfg.enable {
		home.packages = lib.attrValues apps ++ tools;

		# Idle, wallpaper, night light and polkit daemons. Home-manager only
		# provides the user units here; settings stay empty on purpose so the
		# configs keep coming from the linked hypr directory.
		services.hypridle.enable = true;
		# The long-idle flag (hypr/hypridle.conf) is true only while the
		# hypridle that wrote it lives: a restarted one counts anew.
		systemd.user.services.hypridle.Service.ExecStartPre =
			"${pkgs.coreutils}/bin/rm -f %t/hypridle-long-idle";
		services.hyprpaper.enable = true;
		services.hyprsunset.enable = true;
		services.hyprpolkitagent.enable = true;

		# On-screen display for the volume keys (swayosd-client changes the
		# volume itself and tells the server to draw it) and for brightness.sh,
		# which hands it the level it set. The stock unit is already ordered
		# after graphical-session.target and waits for WAYLAND_DISPLAY. The
		# libinput backend (a system service that watches the keys itself for
		# caps lock and the like) is not needed for any of this and stays off.
		#
		# stylePath: the linked swayosd/style.css, the bar's colours. Named
		# outright because the server otherwise wants a system stylesheet in
		# /etc/xdg first, where a home-manager package puts nothing. It is read
		# once at start: restart swayosd.service after editing it.
		services.swayosd = {
			enable = true;
			stylePath = "${config.xdg.configHome}/swayosd/style.css";
		};

		# Walker runs resident (--gapplication-service) so the bind opens it
		# instantly; elephant is its data/exec backend and spawns apps as transient
		# scopes. Config stays a linked dir via apps; settings here are left empty
		# so the module writes no config.toml.
		services.elephant.enable = true;
		services.walker = {
			enable = true;
			systemd.enable = true;
		};

		# The stock units only carry WantedBy=graphical-session.target, so at login
		# they race uwsm finalize and capture an environment without
		# WAYLAND_DISPLAY - every app elephant then spawns inherits it and dies on
		# startup. Order them after the session so they see the full env.
		#
		# Elephant scans the desktop entries once at startup, so a newly installed
		# package is invisible to the launcher until it restarts. home.path is the
		# profile holding every home.packages entry, so naming it as a restart
		# trigger makes home-manager's sd-switch restart the launcher on any
		# rebuild that changed the package set. Walker Requires= elephant, but the
		# trigger is on both so a stop/start of elephant never leaves walker down.
		systemd.user.services.elephant.Unit = {
			After = [ "graphical-session.target" ];
			PartOf = [ "graphical-session.target" ];
			X-Restart-Triggers = [ "${config.home.path}" ];
		};
		systemd.user.services.walker.Unit = {
			After = [ "graphical-session.target" ];
			PartOf = [ "graphical-session.target" ];
			X-Restart-Triggers = [ "${config.home.path}" ];
		};

		# Per-window keyboard layout. Hyprland has no native option, so this daemon
		# tracks focus and layout events on the IPC socket and restores each
		# window's layout via switchxkblayout on the main keyboard - keyd's virtual
		# device, the one every keystroke comes through. Any toggle (xkb
		# SUPER+SPACE, waybar click) is picked up from activelayout events.
		systemd.user.services.hyprland-per-window-layout = {
			Unit = {
				Description = "Per-window keyboard layout for Hyprland";
				After = [ "graphical-session.target" ];
				PartOf = [ "graphical-session.target" ];
			};
			Service = {
				ExecStart = lib.getExe pkgs.hyprland-per-window-layout;
				Restart = "on-failure";
			};
			Install.WantedBy = [ "graphical-session.target" ];
		};

		# Keeps other X servers off Hyprland's display number, see the script.
		# DISPLAY comes from the session environment uwsm exports to systemd.
		systemd.user.services.x11-display-guard = {
			Unit = {
				Description = "Hold the abstract socket of Hyprland's X display";
				After = [ "graphical-session.target" ];
				PartOf = [ "graphical-session.target" ];
			};
			Service = {
				ExecStart = pkgs.writers.writePython3 "x11-display-guard" {
					doCheck = false;
				} (builtins.readFile ./x11-display-guard.py);
				Restart = "on-failure";
			};
			Install.WantedBy = [ "graphical-session.target" ];
		};

		# One waybar instance per monitor so a bar can be hidden per output
		# (SIGUSR1 toggles a whole waybar process). waybar_output.sh pins the
		# shared config to %i; autostart.lua starts an instance per monitor and
		# follows hotplug via hl.on monitor.added/removed.
		systemd.user.services."waybar@" = {
			Unit = {
				Description = "Waybar on output %i";
				After = [ "graphical-session.target" ];
				PartOf = [ "graphical-session.target" ];
				# waybar reads config.jsonc only at start, and nix cannot see the
				# linked file change, so its hash goes into the unit: sd-switch then
				# restarts the running instances on a rebuild that edited it.
				# style.css needs nothing, reload_style_on_change covers it.
				X-Restart-Triggers = [ (builtins.hashFile "sha256" ../../../../waybar/config.jsonc) ];
			};
			Service = {
				ExecStart = "%h/.config/hypr/hypr/scripts/waybar_output.sh run %i";
				# absolute: systemd units get no PATH lookup for kill
				ExecReload = "${pkgs.util-linux}/bin/kill -SIGUSR2 $MAINPID";
				Restart = "on-failure";
			};
		};

		xdg.configFile = lib.mapAttrs (name: _: link name) apps // {
			"hypr" = link "hypr";
			"uwsm" = link "uwsm";
			"swayosd" = link "swayosd";
		} // lib.optionalAttrs (cfg.localConfig != "") {
			"hypr-local/hyprland.lua".text = cfg.localConfig;
		} // lib.optionalAttrs (cfg.secondaryDisplay != "") {
			"hypr-local/secondary_display.sh".text = cfg.secondaryDisplay;
		} // lib.optionalAttrs (cfg.airRaidRegion != "") {
			"hypr-local/air_raid.sh".text = ''HOME_REGION="${cfg.airRaidRegion}"'';
		};
	};
}
