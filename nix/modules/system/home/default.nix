# home-manager inside the system configuration. Imported by the NixOS
# baseline (..) and by the Mac (../../../hosts/mac): the options are the same
# under NixOS and nix-darwin.
{ config, lib, inputs, ... }:

{
	home-manager = {
		useGlobalPkgs = true;
		useUserPackages = false;
		extraSpecialArgs = { inherit inputs; };
		backupFileExtension = "hm-bak";
		# One entry point per user, shared with the standalone flake output. The
		# desktop/gaming home halves gate themselves on osConfig, so hosts only
		# ever pick system features.
		users.${config.dotfiles.user} = {
			imports = [ (../../../homes + "/${config.dotfiles.user}") ];
			# The home speaks the same dotfiles vocabulary but can't see the
			# host's DE; hand it the answers so the GUI groups follow along.
			dotfiles.graphical = lib.mkDefault config.dotfiles.graphical;
			dotfiles.dir = lib.mkDefault config.dotfiles.dir;
		};
	};
}
