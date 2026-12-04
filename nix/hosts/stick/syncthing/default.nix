# The small folders, so the notes and the drop-box are there on a borrowed
# machine. The stick cannot read sops, so the identity behind its
# syncthing_id in facts.nix is two files in the configDir, put there by hand:
#
#   cd ~/.local/state/syncthing    (on the mounted stick: <mnt>/home/vladyslav/...)
#   sops -d --extract '["syncthing"]["stick"]["cert"]' nix/secrets.yaml > cert.pem
#   sops -d --extract '["syncthing"]["stick"]["key"]' nix/secrets.yaml > key.pem
#   chmod 600 key.pem
#
# The copy in sops is only for that: a remade stick gets the same id back and
# the other peers need no change. No GUI password either (it would come from
# sops); the GUI is open on the tailnet only, as on tissot.
{ ... }:

{
	imports = [ ../../../modules/system/syncthing ];
	dotfiles.syncthing.identityFromSops = false;
	dotfiles.syncthing.folders = {
		obsidian = "/home/vladyslav/data/obsidian";
		sync     = "/home/vladyslav/data/sync";
		avatars  = "/home/vladyslav/data/avatars";
	};
}
