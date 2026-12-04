# The portable install on the USB NVMe stick (Transcend ESD310C): the same
# desktop as the other machines, booted on whatever computer the stick is
# plugged into. The stick is a Ventoy drive first; this system lives in two
# partitions behind it and is started from Ventoy's F6 menu (or straight from
# the firmware, where it offers the partition). Layout, the Ventoy side and
# how it was all made: ~/data/obsidian/mine/os/stick.md.
#
#   1  stick        exFAT        Ventoy: ISOs and plain files
#   2  VTOYEFI      FAT          Ventoy's own boot partition
#   3  stick-vault  LUKS2 btrfs  encrypted files, /vault here
#   4  stick-boot   FAT32        /boot: GRUB, kernels, initrds
#   5  stick-root   LUKS2 btrfs  / (subvolumes @, @home, @nix)
#
# Everything is found by partition label, so nothing here names a UUID and
# the config does not change when the stick is remade.
#
# Rebuild on the stick itself: `sudo nixos-rebuild switch`. From another
# machine with the stick plugged in: mount as in the note, then
# `nixos-install --root <mnt> --flake .#stick --no-root-passwd`.
{ config, lib, modulesPath, ... }:

{
	imports = [
		(modulesPath + "/installer/scan/not-detected.nix")
		../../modules/system
		../../modules/system/hyprland
		../../modules/system/ly
		./syncthing
	];

	# The stick travels, so it cannot read the fleet secrets: its host key is
	# not in .sops.yaml, and the one baseline module that wants a secret (the
	# Hermes DeepInfra key) is left out. To change that, enroll the key as
	# ../../modules/system/sops says and drop this line. What it does carry
	# was copied onto it by hand, behind the LUKS passphrase: the syncthing
	# identity (./syncthing) and the home and git ssh keys in ~/.ssh.
	#
	# The tailnet is the baseline's (modules/system/network); the stick joins
	# it once, with `sudo tailscale up --hostname=dstick`, and the login stays
	# in /var/lib/tailscale.
	disabledModules = [ ../../modules/system/agents ];

	nixpkgs.hostPlatform = "x86_64-linux";

	# Unknown hardware: every storage and input driver in the initrd, all the
	# redistributable firmware, microcode for both vendors. No nvidia module on
	# purpose; an NVIDIA machine runs on nouveau.
	hardware.enableAllHardware = true;
	hardware.enableRedistributableFirmware = true;
	hardware.cpu.intel.updateMicrocode = true;
	hardware.cpu.amd.updateMicrocode = true;
	boot.initrd.availableKernelModules = [ "xhci_pci" "uas" "usb_storage" "sd_mod" "nvme" ];
	services.power-profiles-daemon.enable = true;

	# GRUB instead of the baseline's systemd-boot, because /boot is not typed
	# as an EFI system partition: Ventoy's own boot partition is not either,
	# and a firmware that looks for the type would start this system instead
	# of Ventoy. bootctl refuses such a partition, grub-install does not. The
	# removable path (EFI/BOOT/BOOTX64.EFI) and no NVRAM writes: the stick must
	# not leave boot entries in the machines it visits, or in the one it is
	# installed from.
	boot.loader.systemd-boot.enable = lib.mkForce false;
	boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
	boot.loader.grub = {
		enable = true;
		device = "nodev";
		efiSupport = true;
		efiInstallAsRemovable = true;
		# Kernels and initrds are copied to the 1G /boot, and an initrd with
		# every driver is large.
		configurationLimit = 5;
	};

	# One passphrase opens both containers: the initrd asks once and tries
	# the answer on the second. The vault is nofail, so the system still
	# boots if it was given another passphrase or is gone.
	boot.initrd.systemd.enable = true;
	boot.initrd.luks.devices = {
		stick-root = {
			device = "/dev/disk/by-partlabel/stick-root";
			allowDiscards = true;
		};
		stick-vault = {
			device = "/dev/disk/by-partlabel/stick-vault";
			allowDiscards = true;
			crypttabExtraOpts = [ "nofail" ];
		};
	};

	fileSystems = let
		root = subvolume: {
			device = "/dev/mapper/stick-root";
			fsType = "btrfs";
			options = [ "subvol=${subvolume}" "compress=zstd" "noatime" ];
		};
	in {
		"/" = root "@";
		"/home" = root "@home";
		"/nix" = root "@nix";
		"/boot" = {
			device = "/dev/disk/by-partlabel/stick-boot";
			fsType = "vfat";
			options = [ "fmask=0077" "dmask=0077" ];
		};
		"/vault" = {
			device = "/dev/mapper/stick-vault";
			fsType = "btrfs";
			options = [ "nofail" "compress=zstd" "noatime" ];
		};
		# The Ventoy partition, to add ISOs and reach the plain files from here.
		"/ventoy" = {
			device = "/dev/disk/by-label/stick";
			fsType = "exfat";
			options = [ "nofail" "noatime" "uid=${toString config.users.users.${config.dotfiles.user}.uid}" "gid=${toString config.users.groups.${config.dotfiles.user}.gid}" "umask=0022" ];
		};
	};

	# No swap partition (and so no hibernate): the machine changes under it.
	zramSwap.enable = true;

	# The baseline blocks Wi-Fi at every boot. On a borrowed machine Wi-Fi is
	# usually the only network, so here it stays as it was left.
	systemd.services.wifi-off-at-boot.enable = false;

	system.stateVersion = "26.05";
}
