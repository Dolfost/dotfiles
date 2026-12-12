# Syncthing on the Mac, from the same fleet description as the NixOS hosts
# (modules/system/syncthing/fleet.nix), through home-manager's module: a
# launchd agent for syncthing and one that pushes the devices and folders
# below into it over the REST api. Devices and folders added in the GUI are
# wiped the next time that runs, as on the other hosts.
#
# The identity is not installed from here (no sops on the Mac): cert.pem and
# key.pem stay where syncthing made them, in ~/Library/Application
# Support/Syncthing, which is also where Homebrew's syncthing kept its
# config - this one took over that directory as it was. A new Mac means a
# new id in facts.nix, or those two files copied over.
#
# The GUI stays on 127.0.0.1:8384: a laptop sits on networks that are not
# the tailnet.
{ config, lib, ... }:

let
	user = config.dotfiles.user;
	home = config.users.users.${user}.home;
	fleet = import ../../../modules/system/syncthing/fleet.nix { inherit lib; me = "mac"; };
in
{
	home-manager.users.${user}.services.syncthing = {
		enable = true;
		overrideDevices = true;
		overrideFolders = true;
		settings = {
			inherit (fleet) devices;
			folders = fleet.folders {
				books    = "${home}/media/books";
				obsidian = "${home}/data/obsidian";
				avatars  = "${home}/data/avatars";
				guitar   = "${home}/data/guitar";
				sync     = "${home}/data/sync";
				maps     = "${home}/data/maps";
			};
		};
	};
}
