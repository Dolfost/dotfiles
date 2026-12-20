# This box owns every share; the big ones live on /storage, the phone drop-box
# in $HOME.
{ ... }:

{
	imports = [ ../../../modules/system/syncthing ];

	dotfiles.syncthing.folders = {
		books = "/storage/2.5/media/books";
		obsidian = "/storage/data/obsidian";
		avatars = "/storage/2.5/media/avatars";
		guitar = "/home/vladyslav/data/guitar";
		sync = "/home/vladyslav/data/sync";
		maps = "/home/vladyslav/data/maps";
		# The nightly export of Paperless on tissot, a second copy off the phone.
		paperless-backup = "/storage/2.5/media/paperless-backup";
		# The money ledger behind Fava on tissot, a copy.
		ledger = "/home/vladyslav/data/ledger";
	};
}
