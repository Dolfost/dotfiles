# Ledger: the money as a dashboard, https://fava.<tailnet> (../tailscale).
# Fava over a beancount ledger in ~/data/ledger, two files:
#   main.beancount       his: the options, the income accounts, and what he
#                        enters by hand, income above all. Fava's "Add
#                        transaction" appends here, and its editor edits it.
#   receipts.beancount   nobody's: `receipts ledger --write` (./receipts.nix)
#                        rewrites it from the documents in Paperless that
#                        have an amount, after every filing run and hourly,
#                        so a receipt corrected in Paperless is corrected
#                        here. main includes it.
# Fava notices a changed file by itself. The folder is a git repository for
# history, committed hourly like the wiki, and the Syncthing folder `ledger`
# (../syncthing), so what was typed in by hand is also on aorus.
#
# Fava has no accounts and the tailnet has other people on it, so Caddy
# stands in front, on loopback where tailscale serve is the one way in and
# the Tailscale-User-Login it sets can be believed: a request that carries
# somebody else's login is refused. One that carries none comes from a
# tagged device, and those are all his own machines (aorus, labvault).
{ config, lib, pkgs, ... }:

let
	user = config.dotfiles.user;
	owner = "rehanvladyslav@gmail.com"; # his tailnet login
	dir = "/home/${user}/data/ledger";
	favaPort = 5005;
	port = 8091;

	# What main.beancount starts as; from then on it is his.
	template = ./ledger-main.beancount;
in
{
	options.dotfiles.ledger = {
		file = lib.mkOption {
			type = lib.types.str;
			default = "${dir}/receipts.beancount";
			readOnly = true;
			description = "The beancount file `receipts ledger --write` writes.";
		};
		port = lib.mkOption {
			type = lib.types.port;
			default = port;
			readOnly = true;
			description = "Where the dashboard listens, for tailscale serve.";
		};
	};

	config = {
		# bean-check, to check the ledger after a hand edit.
		environment.systemPackages = [ pkgs.beancount ];

		systemd.services.fava = {
			description = "Fava: the money dashboard";
			wantedBy = [ "multi-user.target" ];
			path = [ pkgs.coreutils ];
			serviceConfig = {
				User = user;
				Group = "users";
				ExecStartPre = pkgs.writeShellScript "ledger-init" ''
					mkdir -p ${dir}
					[ -e ${dir}/main.beancount ] || install -m 0644 ${template} ${dir}/main.beancount
					# The include has to exist; the first filing run writes the real one.
					[ -e ${dir}/receipts.beancount ] || : > ${dir}/receipts.beancount
				'';
				ExecStart = "${pkgs.fava}/bin/fava --host 127.0.0.1 --port ${toString favaPort} ${dir}/main.beancount";
				Restart = "on-failure";
				RestartSec = 10;
			};
		};

		systemd.services.ledger-commit = {
			description = "Commit changes of the ledger";
			after = [ "fava.service" ];
			startAt = "hourly";
			path = [ pkgs.git ];
			serviceConfig = {
				Type = "oneshot";
				User = user;
				WorkingDirectory = dir;
			};
			script = ''
				[ -d .git ] || git init -q -b main
				git add -A
				git diff --cached --quiet \
					|| git -c user.name=ledger -c user.email=ledger@tissot commit -q -m "Ledger"
			'';
		};

		services.caddy.virtualHosts."http://:${toString port}".extraConfig = ''
			bind 127.0.0.1
			@other {
				header Tailscale-User-Login *
				not header Tailscale-User-Login ${owner}
			}
			respond @other "Not yours." 403
			reverse_proxy 127.0.0.1:${toString favaPort}
		'';
	};
}
