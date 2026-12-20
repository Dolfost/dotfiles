# Receipts: the `receipts` command (./receipts.py), for the sessions and the
# person at this machine: look at what was scanned into Paperless (on tissot,
# hosts/tissot/services/paperless.nix), correct how a receipt was filed, ask
# what the month cost. The receipts skill (claude/skills/receipts) is how
# Claude Code uses it.
#
# The filing itself does not happen here: tissot runs the timer and the
# headless sessions (hosts/tissot/services/receipts.nix, which says how the
# whole thing works), so a scan is filed while this machine sleeps. To have
# the inbox filed now (a scan starts a run by itself when it arrives):
#   ssh -p 2222 dtissot sudo systemctl start receipts-check
#
# The command works as Paperless's `claude` account, which sees only
# documents without an owner. Its API token is not in sops but in a file on
# each machine that uses it, ~/.config/receipts/token (0600).
#
#   receipts list                  what waits, and what is left for review
#   receipts show 41               one document
#   receipts report 2026-12        the month, as the wiki page
{ config, lib, pkgs, ... }:

let
	cfg = config.dotfiles.receipts;
	inherit (lib) mkOption mkIf types;

	receipts = pkgs.writers.writePython3Bin "receipts" {
		doCheck = false;
	} (builtins.readFile ./receipts.py);
in
{
	options.dotfiles.receipts = {
		enable = mkOption {
			type = types.bool;
			default = false;
			description = "The `receipts` command.";
		};
		url = mkOption {
			type = types.str;
			default = "https://paperless.faun-castor.ts.net";
			description = "Paperless.";
		};
		tokenFile = mkOption {
			type = types.str;
			default = "~/.config/receipts/token";
			description = "File with the API token of Paperless's `claude` account.";
		};
		currency = mkOption {
			type = types.str;
			default = "UAH";
			description = "The currency of an amount given without one.";
		};
		wiki = {
			ssh = mkOption {
				type = types.listOf types.str;
				default = [ "ssh" "-o" "BatchMode=yes" "-p" "2222" "dtissot" ];
				description = "The command that reaches the wiki's host.";
			};
			dir = mkOption {
				type = types.str;
				default = "data/wiki";
				description = "The wiki's folder there.";
			};
		};
	};

	config = mkIf cfg.enable {
		home.packages = [ receipts ];

		xdg.configFile."receipts/config.json".text = builtins.toJSON {
			inherit (cfg) url tokenFile currency wiki;
		};
	};
}
