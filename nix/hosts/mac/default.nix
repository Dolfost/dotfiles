# The MacBook Air (Apple silicon), under nix-darwin: what the NixOS hosts
# get from modules/system, as far as it means anything on macOS. The home is
# the same nix/homes/vladyslav as everywhere, with the GUI groups off: they
# are Linux desktop apps, and the Mac's apps are Homebrew casks (./homebrew).
#
# Nix itself comes first, from the official installer (nixos.org/download);
# nix-darwin then manages the daemon and nix.conf. Not Determinate's
# installer: that one keeps Nix to itself and the nix.* options below would
# have to go. The first switch, before there is a darwin-rebuild:
#
#   sudo nix --extra-experimental-features 'nix-command flakes' \
#     run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake ~/dotfiles
#
# After that `sudo darwin-rebuild switch`, from anywhere.
#
# Not managed here, and left as they were set up by hand: the hostname
# (dmac), Tailscale (the app) and syncthing (Homebrew's service, with the
# identity facts.nix records).
{ config, pkgs, inputs, ... }:

let
	user = config.dotfiles.user;
in
{
	imports = [
		../../modules/system/dotfiles
		../../modules/system/home
		./homebrew
		./ssh
	];

	nixpkgs.hostPlatform = "aarch64-darwin";
	nixpkgs.config.allowUnfree = true;

	environment.systemPackages = import ../../modules/system/packages { inherit pkgs inputs; };

	dotfiles.dir = "/Users/${user}/dotfiles";

	# Homebrew and the user defaults below are applied as this account.
	system.primaryUser = user;
	# home-manager takes the home directory from here.
	users.users.${user}.home = "/Users/${user}";

	nix.settings.experimental-features = [ "nix-command" "flakes" ];
	# Both weekly, at night (launchd runs a missed one after wake).
	nix.gc = { automatic = true; options = "--delete-older-than 14d"; };
	nix.optimise.automatic = true;

	# Lets plain `darwin-rebuild switch` find the flake: it defaults to
	# /etc/nix-darwin/flake.nix, which may be a symlink to the real one. A
	# string and not a path literal, as for /etc/nixos (modules/system/nix),
	# so that it stays a link to the live checkout.
	environment.etc."nix-darwin/flake.nix".source = "${config.dotfiles.dir}/flake.nix";

	# No sops here: the Mac's host key is not in .sops.yaml, so it reads none
	# of the fleet's secrets, and nothing it runs wants one. To change that,
	# enroll the key as modules/system/sops says and add sops-nix's
	# darwinModules.sops in utils.nix.

	system.defaults = {
		screencapture.disable-shadow = true;
		NSGlobalDomain = {
			# Faster than System Settings goes: its sliders stop at 15 (225 ms)
			# and 2 (30 ms).
			InitialKeyRepeat = 12;
			KeyRepeat = 1;
		};
	};

	home-manager.users.${user} = { config, pkgs, inputs, ... }: let
		unstable = import inputs.nixpkgs-unstable {
			system = pkgs.stdenv.hostPlatform.system;
		};
	in {
		# The two apps of the Linux desktop and media groups that the Mac has
		# too, without the rest of those groups. wezterm is a cask; zathura is
		# nixpkgs': a command, not an app bundle, so macOS cannot be told to
		# open PDFs with it. From unstable: in 26.05 appstream, which every
		# plugin needs to build, does not link on macOS.
		home.packages = [ unstable.zathura ];
		xdg.configFile = {
			"wezterm" = config.lib.dotfiles.link "wezterm";
			"zathura" = config.lib.dotfiles.link "zathura";
		};

		# The Elamon terminal client (modules/user/elamon-tui) for tissot's
		# elamond. Paired once by hand: `elamond pair` on tissot, `elamon-tui
		# pair tissot.<tailnet>` here.
		dotfiles.elamon-tui.enable = true;
	};

	system.stateVersion = 7; # DO NOT CHANGE
}
