# The tailnet node for the phone lives here, not on the Alpine host: the
# guest shares the host's network namespace, so tailscale0 is the phone's
# for every service on it. /dev/net/tun and CAP_NET_ADMIN come from the
# .nspawn unit (pmos/etc/systemd/nspawn/nixos.nspawn).
#
# Tailscale services front the local ones with their own names and
# certificates on the tailnet, as on aorus (hosts/aorus/services): ntfy is
# https://ntfy.<tailnet>, Pi-hole's web UI https://pihole.<tailnet>, the
# guide https://docs.<tailnet> (services/docs.nix), the homelab wiki
# https://wiki.<tailnet> (services/wiki.nix), the document archive
# https://paperless.<tailnet> (services/paperless.nix), the expenses
# dashboard https://fava.<tailnet> (services/ledger.nix), and
# https://dash.<tailnet> is Elamon's page (power/elamon.nix): elamond serves
# it over HTTPS with a certificate of its own, which only loopback sees, so
# serve does not check it. The service itself is made in the admin console;
# the serve config lives in tailscaled's state, so each oneshot is idempotent.
#
# The node is also a peer relay (tailscale.com/kb/1591/peer-relays): devices
# behind a hard NAT (loq in the dorm) that cannot hole-punch to each other
# forward their WireGuard packets through UDP 40000 here instead of DERP.
# The home router forwards that port to this phone, and the Alpine host's
# nftables opens it (pmos/etc/nftables.d/60_tissot.nft). Who may use it is a
# grant in the admin console:
#   { "src": ["autogroup:member"], "dst": ["tag:dtissot"],
#     "app": { "tailscale.com/cap/relay": [] } }
{ config, lib, ... }:

let
	tailscale = "${config.services.tailscale.package}/bin/tailscale";
	serve = svc: target: {
		"tailscale-serve-${svc}" = {
			description = "tailscale serve: svc:${svc} https -> ${target}";
			after = [ "tailscaled.service" ];
			wants = [ "tailscaled.service" ];
			wantedBy = [ "multi-user.target" ];
			serviceConfig = {
				Type = "oneshot";
				RemainAfterExit = true;
				Restart = "on-failure";
				RestartSec = 15;
				ExecStart = "${tailscale} serve --yes --service=svc:${svc} --https=443 ${target}";
			};
			unitConfig.StartLimitIntervalSec = 0;
		};
	};
in
{
	services.tailscale = {
		enable = true;
		openFirewall = true;
		extraSetFlags = [ "--relay-server-port=40000" ];
	};

	systemd.services = lib.mkMerge [
		(serve "ntfy" "http://127.0.0.1:2586")
		(serve "pihole" "http://127.0.0.1:8080")
		(serve "docs" "http://127.0.0.1:8090")
		(serve "wiki" "http://127.0.0.1:${toString config.services.silverbullet.listenPort}")
		(serve "paperless" "http://127.0.0.1:${toString config.services.paperless.port}")
		(serve "fava" "http://127.0.0.1:${toString config.dotfiles.ledger.port}")
		(serve "dash" "https+insecure://127.0.0.1:${toString config.services.elamond.settings.port}")
	];
}
