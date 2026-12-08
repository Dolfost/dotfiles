{ osConfig ? { }, config, lib, pkgs, ... }:
let
	pinSecretStore = pkg: pkgs.symlinkJoin {
		inherit (pkg) name;
		paths = [ pkg ];
		nativeBuildInputs = [ pkgs.makeWrapper ];
		postBuild = ''
			for bin in $out/bin/*; do
				wrapProgram "$bin" --add-flags --password-store=gnome-libsecret
			done
		'';
	};
in
{
	options.dotfiles.work.enable = lib.mkOption {
		type = lib.types.bool;
		# GUI-only apps: stay off on headless machines even when they run netbird.
		default = config.dotfiles.graphical && (osConfig.services.netbird.enable or false);
		description = "Work apps. Follows the host's netbird on NixOS.";
	};

	config = lib.mkIf config.dotfiles.work.enable {
		home.packages = [ (pinSecretStore pkgs.element-desktop) ];

		# The work Matrix in a terminal, shown as a corner overlay
		# (hypr/hypr/iamb.lua). It keeps a session and keys of its own, apart
		# from Element's: the first run asks for the password, and the new
		# device is then verified from Element.
		programs.iamb = {
			enable = true;
			settings = {
				default_profile = "work";
				profiles.work = {
					user_id = "@vlad:matrix.app35.org.ua";
					url = "https://matrix.app35.org.ua";
				};
				# A bell and nothing else: the overlay's terminal turns it into a
				# popup with no room, sender or text in it (wezterm/iamb.lua).
				settings.notifications = {
					enabled = true;
					via = "bell";
					show_message = false;
				};
			};
		};
	};
}
