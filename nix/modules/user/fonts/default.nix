# Fonts the GUI features render with (waybar, wezterm, dunst, walker).
{ config, lib, pkgs, ... }:

{
	options.dotfiles.fonts.enable = lib.mkOption {
		type = lib.types.bool;
		default = config.dotfiles.graphical;
		description = "Fonts for the GUI app groups.";
	};

	config = lib.mkIf config.dotfiles.fonts.enable {
		home.packages = [
			pkgs.corefonts
			pkgs.vista-fonts
			pkgs.nerd-fonts.iosevka
			# For Inkscape/GIMP work. Not pkgs.lobster - that is the programming
			# language.
			(pkgs.google-fonts.override { fonts = [ "Lobster" "Comfortaa" ]; })
		];

		# Wires profile fonts into the user fontconfig - on NixOS and bare distros
		# alike.
		fonts.fontconfig.enable = true;
	};
}
