# Folders this laptop carries; aorus owns the canonical copies on /storage.
{ ... }:

{
	imports = [ ../../../modules/system/syncthing ];

	dotfiles.syncthing.folders = {
		books    = "/home/vladyslav/data/books";
		obsidian = "/home/vladyslav/data/obsidian";
		avatars  = "/home/vladyslav/data/avatars";
		guitar   = "/home/vladyslav/data/guitar";
		sync     = "/home/vladyslav/data/sync";
		maps     = "/home/vladyslav/data/maps";
	};
}
