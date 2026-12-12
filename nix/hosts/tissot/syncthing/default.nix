# The phone is the always-on peer, so a change made anywhere lands somewhere
# even when the desktops are off. The small folders are on the internal
# storage; the books and the guitar presets are on the SD card (../storage).
# Its identity was generated on the device (facts.nix has the id), not in
# sops.
{ ... }:

{
	imports = [ ../../../modules/system/syncthing ];
	dotfiles.syncthing.identityFromSops = false;
	dotfiles.syncthing.folders = {
		obsidian = "/home/vladyslav/data/obsidian";
		sync     = "/home/vladyslav/data/sync";
		avatars  = "/home/vladyslav/data/avatars";
		books    = "/home/vladyslav/storage/books";
		guitar   = "/home/vladyslav/storage/guitar";
	};
}
