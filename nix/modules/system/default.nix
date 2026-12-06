# Baseline every NixOS host imports. Features (./desktop, ./gaming) are
# picked per host. ./dotfiles, ./packages and ./home are the part the Mac
# shares (hosts/mac).
{ pkgs, inputs, ... }:

{
	imports = [
		./dotfiles
		./home
		./boot
		./locale
		./audio
		./bluetooth
		./network
		./nix
		./input
		./user
		./kernel
		./sops
		./agents
	];
	config = {
		environment.systemPackages = import ./packages { inherit pkgs inputs; };
		home-manager.startAsUserService = true;
	};
}
