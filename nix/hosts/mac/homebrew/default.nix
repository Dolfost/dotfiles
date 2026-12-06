# Homebrew on the Mac, all of it from here: Homebrew itself (nix-homebrew,
# at the version flake.lock pins; `nix flake update nix-homebrew` moves it)
# and what it has installed (nix-darwin's homebrew module, which feeds it a
# Brewfile on every switch).
#
# The lists below are the whole truth: a switch installs what is missing
# and uninstalls every formula, cask and tap that is not written here, so a
# `brew install` by hand lasts until the next switch. Nothing is upgraded
# on a switch; `brew upgrade` is still run by hand.
#
# What is here is what Nix has no good answer for on macOS: the GUI apps
# (nixpkgs has few of them for macOS) and the formulae nothing in the Nix
# config brings. The command-line tools come from Nix
# (modules/system/packages, the home).
{ config, inputs, ... }:

{
	imports = [ inputs.nix-homebrew.darwinModules.nix-homebrew ];

	nix-homebrew = {
		enable = true;
		user = config.dotfiles.user;
		# Homebrew was installed by hand first (brew.sh). This lets
		# nix-homebrew replace that copy of Homebrew's own code; taps and
		# everything installed stay.
		autoMigrate = true;
		# zsh/zprofile already runs `brew shellenv`.
		enableZshIntegration = false;
	};

	homebrew = {
		enable = true;
		onActivation.cleanup = "uninstall";

		# Homebrew loads nothing from a tap that is not its own unless the tap
		# is trusted; without it the switch stops at the first such cask.
		taps = [
			# The repository itself is the tap, so it needs its address.
			{
				name = "dolfost/stickpile";
				clone_target = "https://github.com/Dolfost/stickpile";
				trusted = true;
			}
		];

		brews = [
			# Build tools and the libraries built against
			"cmake" "make" "doxygen"
			"qt" "opencv" "pytorch" "gstreamer"
			# GNU userland over the BSD one (zsh/zsh/exports.zsh puts it first)
			"coreutils"
			# Documents
			"pandoc" "csvkit" "pngpaste"
			# Media
			"mpv" "rmpc" "carla"
			# Linux VMs (pmbootstrap for tissot lives in one)
			"lima"
			# Services. syncthing runs as Homebrew's launchd agent (`brew
			# services`); tailscale is the CLI beside the app.
			"syncthing" "tailscale"
		];

		casks = [
			# Terminal and fonts
			"wezterm"
			"font-iosevka-nerd-font" "font-cozette" "font-lobster"
			# Browser, notes, documents
			"firefox" "obsidian" "skim" "mactex-no-gui" "drawio" "gimp" "freecad"
			# Messengers
			"telegram-desktop" "discord" "signal" "element"
			# The sticker library's client (the server is
			# hosts/aorus/services/stickpile.nix)
			"stickpile"
			# Guitar rig
			"reaper" "tone3000" "pluginval"
			# Games, and aorus' and loq's Sunshine
			"steam" "moonlight"
			# Misc
			"keyboardcleantool" "dot"
		];
	};
}
