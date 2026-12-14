# ~/.ssh/config generated from the fleet facts (../../../facts.nix).
# Canonicalization tries <name>.<ts_network> first, so a bare `ssh dloq`
# resolves through the tailnet on every machine; if that fails it falls back to
# the local resolver. Blocks that overlap the *.wg / *.ts.net catch-all are
# dag-ordered before it so their user/port win.
#
# Only network-wide hosts live here; each machine adds its own extras
# from nix/hosts/<name>/ssh.nix (the settings attrsets merge).
{ osConfig ? { }, lib, ... }:

let
	facts = import ../../../facts.nix;
	net = facts.ts_network;
	home_key = "~/.ssh/home";
	me = osConfig.networking.hostName or null;

	catch_all = "*.wg *.${net}";
	before_catch_all = lib.hm.dag.entryBefore [ catch_all ];

	# Machines that are not vladyslav@:22 on the tailnet: the phones (termux:
	# their own user and port) and labvault (admin).
	foreign = lib.filterAttrs (_: machine: machine ? user) facts.hosts;
	foreign_blocks = lib.mapAttrs' (name: machine:
		let d = machine.ts_hostname; in
		lib.nameValuePair "${d} ${d}.wg ${d}.${net}" (before_catch_all ({
			User = machine.user;
		} // lib.optionalAttrs (machine ? port) {
			Port = machine.port;
		}))) foreign;

	# LAN fallbacks for when the tailnet is not up: the bare machine name hits
	# the wired address, <name>w the wifi one. Only the other machines - no host
	# needs a block for itself.
	lan_block = machine: address: {
		HostName = address;
		User = machine.user or "vladyslav";
		IdentityFile = home_key;
	};
	# <name>-nix is a NixOS guest running beside the machine's own sshd (the
	# phone): same address, its nix_port. lan_host is for a machine without a
	# fixed address: the name it answers to on its LAN.
	lan_blocks = lib.concatMapAttrs (name: machine:
		lib.optionalAttrs (name != me) (
			lib.optionalAttrs (machine ? lan_ipv4) { ${name} = lan_block machine machine.lan_ipv4; }
			// lib.optionalAttrs (machine ? lan_host) { ${name} = lan_block machine machine.lan_host; }
			// lib.optionalAttrs (machine ? lan_wifi_ipv4) { "${name}w" = lan_block machine machine.lan_wifi_ipv4; }
			// lib.optionalAttrs (machine ? lan_ipv4 && machine ? nix_port) {
				"${name}-nix" = lan_block machine machine.lan_ipv4 // { Port = machine.nix_port; };
			}))
		facts.hosts;
in
{
	programs.ssh = {
		enable = true;
		enableDefaultConfig = false;

		extraOptionOverrides = {
			CanonicalizeHostname = "yes";
			CanonicalDomains = net;
			CanonicalizeMaxDots = "0";
			CanonicalizeFallbackLocal = "yes";
		};

		settings = foreign_blocks // lan_blocks // {
			${catch_all} = {
				User = "vladyslav";
				IdentityFile = home_key;
			};

			"github.com" = {
				User = "git";
				IdentityFile = "~/.ssh/git";
			};
			# svc:gitlab on the tailnet, ssh forwarded to the container.
			"gitlab" = {
				User = "git";
				IdentityFile = "~/.ssh/gitlab";
				IdentitiesOnly = "yes";
			};
			# svc:labvault on the tailnet: the work GitLab's git over ssh, whose
			# git user is gitlab. By its full name, because the bare `labvault`
			# is the machine itself on the office LAN (facts.nix), as admin.
			"labvault.${net}" = before_catch_all {
				User = "gitlab";
				IdentityFile = "~/.ssh/gitlab";
				IdentitiesOnly = "yes";
			};
			# The same GitLab on the office LAN, the name its clone URLs carry.
			"gitlab.labvault.local" = {
				User = "gitlab";
				IdentityFile = "~/.ssh/gitlab";
				IdentitiesOnly = "yes";
			};
		};
	};
}
