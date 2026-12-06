{
	description = "NixOS + nix-darwin + home-manager configuration";

	inputs = {
		nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
		nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
		home-manager = {
			url = "github:nix-community/home-manager/release-26.05";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# The Mac's system half (nix/hosts/mac), what NixOS is to the others.
		# Its release branch has to match nixpkgs'.
		nix-darwin = {
			url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# Homebrew itself on the Mac (nix/hosts/mac/homebrew), at the version
		# this pins. `nix flake update nix-homebrew` moves to a newer one.
		nix-homebrew.url = "github:zhaofengli/nix-homebrew";
		sops-nix = {
			url = "github:Mic92/sops-nix";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		herdr.url = "github:herdrdev/herdr/v0.9.5";
		hermes-agent.url = "github:NousResearch/hermes-agent";
		# Pi ships its own flake; stable is fast-forwarded to each release by
		# upstream CI, so bumping it is just `nix flake update pi`.
		pi.url = "github:earendil-works/pi/stable";
		# stickpile, the sticker library. The server runs on aorus as a quadlet
		# (hosts/aorus/services/stickpile.nix); this input brings the client and
		# its home-manager module (modules/user/stickpile). Built against our
		# nixpkgs so the GTK popup uses the same libraries as the session.
		# stable is fast-forwarded to each release by upstream CI, so bumping
		# it is just `nix flake update stickpile`, like pi. The server image
		# follows releases on its own (podman-auto-update.timer).
		stickpile = {
			url = "github:Dolfost/stickpile/stable";
			inputs.nixpkgs.follows = "nixpkgs";
			inputs.home-manager.follows = "home-manager";
		};
		# The UPS dashboard and its history recorder (hosts/aorus/power), pinned
		# to a release tag like herdr; a new release is a new tag here. Until
		# the next one, the outlets-fit-rows branch (the Load card lists every
		# outlet a power station has instead of eight; polls every second).
		upst = {
			url = "github:Dolfost/upst/13e822f509c63726ec29002b763e8a31b857a9a4";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# The EcoFlow's NUT server over Bluetooth (hosts/tissot/power), on its
		# stable branch: the latest release. `nix flake update nutflow` moves
		# to a newer one.
		nutflow = {
			url = "github:Dolfost/nutflow/stable";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# Elamon's service, elamond: tissot and the EcoFlow in the Elamon app
		# on Android (hosts/tissot/power/elamon.nix). Pinned by tag: a newer
		# release is a new tag here, then `nix flake update elamon`.
		elamon = {
			url = "github:Elaizes/elamon/v0.11.6";
			inputs.nixpkgs.follows = "nixpkgs";
			inputs.nutflow.follows = "nutflow"; # its VM test's only, never built here
		};
		# Elamon in a terminal (modules/user/elamon-tui), a client of that
		# elamond. stable is fast-forwarded to each release by its release
		# workflow, so bumping it is just `nix flake update elamon-tui`, like
		# stickpile.
		elamon-tui = {
			url = "github:Dolfost/elamon-tui/stable";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# ssh-chat, the LAN chat on loq (modules/system/ssh-chat), from my fork:
		# images that are shown only when asked for, replies, and copying a
		# message from the keyboard. It brings the server and ssh-chat-paste,
		# the helper behind Ctrl+V in the chat window. Follows the fork's
		# master: `nix flake update ssh-chat` moves to a newer one.
		ssh-chat = {
			url = "github:Dolfost/ssh-chat";
			inputs.nixpkgs.follows = "nixpkgs";
		};
	};

	outputs = inputs@{ self, nixpkgs, home-manager, ... }:
	let
		utils = import ./nix/utils.nix { inherit inputs nixpkgs home-manager; };
	in {
		nixosConfigurations = {
			aorus = utils.make_host "aorus";
			loq = utils.make_host "loq";
			# aarch64 container on the postmarketOS phone, see nix/hosts/tissot.
			tissot = utils.make_host "tissot";
			# The portable install on the USB NVMe, see nix/hosts/stick.
			stick = utils.make_host "stick";
		};
		darwinConfigurations = {
			# The MacBook Air, see nix/hosts/mac. Under its hostname, which there
			# is the tailscale name: darwin-rebuild looks the machine up by it.
			dmac = utils.make_darwin "mac";
		};
		homeConfigurations = {
			vladyslav = utils.make_home "vladyslav";
		};
	};
}
