# The stick (../../hosts/stick) plugged into this machine: its partitions
# under /stick, laid out as the stick sees them itself, so /stick is the
# --root for nixos-install and /stick/home/vladyslav is its home.
#
#   /stick         stick-root   LUKS2 btrfs, subvolume @ (@home and @nix below)
#   /stick/boot    stick-boot   FAT32
#   /stick/vault   stick-vault  LUKS2 btrfs
#   /stick/ventoy  stick        exFAT, the Ventoy partition
#
# Nothing is mounted or unlocked at boot or on plugging in: everything is
# noauto, here and in crypttab. `sudo stick-mount` brings it all up and asks
# for the passphrase once (the vault is tried with the same one);
# `sudo stick-umount` unmounts and closes both containers. A single piece is
# `sudo systemctl start stick-vault.mount`: the mount unit pulls in whatever
# it sits on, the container included.
#
# For the machines the stick is plugged into, never for the stick itself:
# there these are /, /home and the rest, and the names would collide.
{ config, pkgs, ... }:

let
	user = config.dotfiles.user;
	btrfs = container: subvolume: {
		device = "/dev/mapper/${container}";
		fsType = "btrfs";
		options = [ "noauto" "compress=zstd" "noatime" ]
			++ (if subvolume == null then [ ] else [ "subvol=${subvolume}" ]);
	};
	units = "stick-home.mount stick-nix.mount stick-boot.mount stick-vault.mount stick-ventoy.mount";
in
{
	environment.etc.crypttab.text = ''
		stick-root /dev/disk/by-partlabel/stick-root none noauto,discard
		stick-vault /dev/disk/by-partlabel/stick-vault none noauto,discard
	'';

	fileSystems = {
		"/stick" = btrfs "stick-root" "@";
		"/stick/home" = btrfs "stick-root" "@home";
		"/stick/nix" = btrfs "stick-root" "@nix";
		"/stick/vault" = btrfs "stick-vault" null;
		"/stick/boot" = {
			device = "/dev/disk/by-partlabel/stick-boot";
			fsType = "vfat";
			options = [ "noauto" "fmask=0077" "dmask=0077" ];
		};
		"/stick/ventoy" = {
			device = "/dev/disk/by-label/stick";
			fsType = "exfat";
			options = [ "noauto" "noatime" "uid=${toString config.users.users.${user}.uid}" "gid=${toString config.users.groups.${user}.gid}" "umask=0022" ];
		};
	};

	environment.systemPackages = [
		(pkgs.writeShellScriptBin "stick-mount" ''
			exec systemctl start ${units}
		'')
		(pkgs.writeShellScriptBin "stick-umount" ''
			umount --recursive /stick
			exec systemctl stop 'systemd-cryptsetup@stick\x2droot.service' 'systemd-cryptsetup@stick\x2dvault.service'
		'')
	];
}
