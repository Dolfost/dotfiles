{ inputs, nixpkgs, home-manager }:

{
	# A host is nix/hosts/<hostname> plus the home-manager module. The
	# baseline (../modules/system) and features (desktop, gaming) are
	# picked inside the host file.
	make_host = hostname: nixpkgs.lib.nixosSystem {
		specialArgs = { inherit inputs; };
		modules = [
			./hosts/${hostname}
			home-manager.nixosModules.home-manager
			inputs.sops-nix.nixosModules.sops
			{ networking.hostName = hostname; }
		];
	};

	# The same for a Mac, with nix-darwin where NixOS is. The hostname is left
	# alone (the Mac keeps the name it has), and there is no sops
	# (nix/hosts/mac says why).
	make_darwin = hostname: inputs.nix-darwin.lib.darwinSystem {
		specialArgs = { inherit inputs; };
		modules = [
			./hosts/${hostname}
			home-manager.darwinModules.home-manager
		];
	};

	# Standalone home-manager for non-NixOS machines. Same entry point as
	# the NixOS-embedded home: nix/homes/<username>.
	make_home = username: home-manager.lib.homeManagerConfiguration {
		pkgs = import nixpkgs {
			system = "x86_64-linux";
			config.allowUnfree = true;
		};
		extraSpecialArgs = { inherit inputs; };
		modules = [ ./homes/${username} ];
	};
}
