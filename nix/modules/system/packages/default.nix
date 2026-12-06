# The command-line tools every machine has, whatever system it runs: the
# NixOS baseline (..) and the Mac (../../../hosts/mac) both put this in
# environment.systemPackages. A list and not a module: import it with
# { inherit pkgs inputs; }.
{ pkgs, inputs }:

let
	unstable = import inputs.nixpkgs-unstable {
		system = pkgs.stdenv.hostPlatform.system;
	};
in
with pkgs; [
	# nodejs: nvim's pandoc-preview plugin serves via `npx browser-sync`
	neovim nodejs tree ripgrep wget git git-lfs tmux btop sops age ssh-to-age
	file
	gnutar zip unzip unrar p7zip
	unstable.zellij
]
