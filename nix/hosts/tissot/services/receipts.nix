# Receipts: Claude files what is scanned into Paperless (./paperless.nix) and
# keeps the expenses from it. Here, next to Paperless and the wiki, so it
# happens whether or not any other machine is awake.
#
# A scan saved into the phone's `scans` folder reaches Paperless through
# Syncthing and is tagged `inbox` there. Its arrival starts receipts-check
# (the path unit at the bottom), which looks at the inbox, one request to
# the port next door, and for a document that waits starts Claude Code,
# headless, with the receipts skill
# (claude/skills/receipts): it reads the scan and records the shop, the
# date, the amount and the category, and a new piece of equipment in the
# wiki. The `receipts` command (modules/user/receipts/receipts.py) then
# takes the document out of the inbox, rewrites the month's page in the wiki
# (expenses/YYYY-MM) and says what happened through ntfy-cmd. A document
# Claude cannot make out goes to the tag `review` instead.
#
# Two things live on the phone and not in this repository:
#   the login of Claude Code     once, as the user:  ssh -t -p 2222 dtissot claude
#   ~/.config/receipts/monobank-token   the personal token of api.monobank.ua,
#                                read-only: statements and balances (0600)
#   ~/.config/receipts/token     the API token of Paperless's `claude`
#                                account (0600). A new one:
#                                sudo paperless-manage drf_create_token -r claude
# That account is no admin and sees only documents without an owner: what
# came through the scan folder, and none of what was uploaded by hand.
#
#   receipts list                  what waits, and what is left for review
#   receipts check --dry-run       what a run would file
#   sudo systemctl start receipts-check        a run now
#   journalctl -u receipts-check               what Claude said
{ config, lib, pkgs, inputs, ... }:

let
	user = config.dotfiles.user;
	home = "/home/${user}";
	unstable = import inputs.nixpkgs-unstable {
		system = pkgs.stdenv.hostPlatform.system;
		config.allowUnfree = true;
	};
	claude = unstable.claude-code;
	# Written by Paperless whenever it has imported a document.
	arrived = "${config.services.paperless.dataDir}/arrived";

	settings = {
		url = "https://paperless.faun-castor.ts.net";
		api = "http://127.0.0.1:${toString config.services.paperless.port}";
		tokenFile = "~/.config/receipts/token";
		currency = "UAH";
		# The same documents as a beancount file, for Fava (./ledger.nix).
		ledger = config.dotfiles.ledger.file;
		# Monobank: every card and jar, from this day on. The first sync walks
		# the whole stretch a month and a minute at a time (the bank answers
		# one request a minute), later ones only look at the last week again.
		bank = { tokenFile = "~/.config/receipts/monobank-token"; since = "2026-01-01"; };
		maxPerRun = 10;
		topic = "claude";
		# The wiki is a folder here (./wiki.nix), no ssh.
		wiki = { ssh = [ ]; dir = "${home}/data/wiki"; };
		claude = {
			model = null; # whatever Claude Code's own default is
			timeoutMinutes = 20;
			# Nobody is there to approve a tool call, so a headless session
			# gets exactly these and is refused the rest. What it reads is
			# somebody else's text (a receipt, an invoice), and this user has
			# passwordless sudo, so there is no shell beyond these: Paperless
			# and the wiki are reached only through `receipts`, which holds
			# the token and runs fixed commands, and files are written only
			# in the session's own folder (the acceptEdits mode it starts in).
			allowedTools = [
				"Read" "Write" "Skill"
				"Bash(receipts *)"
				"Bash(jq *)"
				"Bash(ls *)"
			];
		};
	};

	script = pkgs.writers.writePython3Bin "receipts" {
		doCheck = false;
	} (builtins.readFile ../../../modules/user/receipts/receipts.py);
	# No home-manager on the phone to put the config under ~/.config.
	receipts = pkgs.writeShellScriptBin "receipts" ''
		export RECEIPTS_CONFIG="''${RECEIPTS_CONFIG:-${pkgs.writeText "receipts.json" (builtins.toJSON settings)}}"
		exec ${script}/bin/receipts "$@"
	'';
in
{
	environment.systemPackages = [ receipts claude ];

	# The skill, from the store: the one this system was built with.
	systemd.tmpfiles.settings."20-receipts" = {
		"${home}/.claude".d = { inherit user; group = "users"; mode = "0755"; };
		"${home}/.claude/skills".d = { inherit user; group = "users"; mode = "0755"; };
		"${home}/.claude/skills/receipts"."L+".argument = "${../../../../claude/skills/receipts}";
	};

	systemd.services.receipts-check = {
		description = "Receipts: file the Paperless inbox";
		after = [ "paperless-web.service" ];
		# Not restarted by a rebuild in the middle of filing.
		restartIfChanged = false;
		path = [ receipts claude pkgs.git pkgs.jq pkgs.coreutils pkgs.bash "/run/current-system/sw" ];
		serviceConfig = {
			Type = "oneshot";
			User = user;
			Group = "users";
			WorkingDirectory = home;
			ExecStart = "${receipts}/bin/receipts check";
			TimeoutStartSec = "4h";
			# The phone has other work: a session may wait its turn.
			Nice = 10;
		};
	};

	# A run starts when a document arrives, not on a clock. Paperless runs
	# this after every import; its sandbox lets it start nothing, but it may
	# write under its data folder, and systemd watches the file.
	# (As a string: the module would write a derivation out as JSON, quotes
	# and all, and Paperless then finds no such file.)
	services.paperless.settings.PAPERLESS_POST_CONSUME_SCRIPT =
		"${pkgs.writeShellScript "paperless-consumed" ''
			${pkgs.coreutils}/bin/date > ${arrived}
		''}";
	systemd.paths.receipts-check = {
		description = "Receipts: a document arrived in Paperless";
		wantedBy = [ "paths.target" ];
		pathConfig.PathChanged = arrived;
	};

	# And hourly, for what an arrival does not cover: a document whose first
	# try failed, one that came in while a full run was going, one tagged
	# inbox by hand. A tick that falls into the nightly export finds
	# Paperless stopped and fails; the next one finds it back.
	systemd.timers.receipts-check = {
		description = "Receipts: file the Paperless inbox";
		wantedBy = [ "timers.target" ];
		timerConfig.OnCalendar = "hourly";
	};

	# The bank's statement, hourly: `receipts bank sync` fetches what is new
	# in every card and jar into ~/.local/state/receipts/bank and rewrites
	# the ledger (./ledger.nix), where a payment that has a scanned receipt
	# becomes one entry with it. One request a minute is all the bank
	# answers, so a run takes as many minutes as there are accounts, and the
	# first one, back to `since`, about an hour.
	systemd.services.receipts-bank = {
		description = "Receipts: fetch Monobank's statement";
		after = [ "network-online.target" ];
		wants = [ "network-online.target" ];
		# A rebuild that changed this unit would otherwise restart it and wait
		# for the whole sync; the next tick runs the new one.
		restartIfChanged = false;
		serviceConfig = {
			Type = "oneshot";
			User = user;
			Group = "users";
			ExecStart = "${receipts}/bin/receipts bank sync";
			TimeoutStartSec = "6h";
			Nice = 10;
		};
	};
	systemd.timers.receipts-bank = {
		description = "Receipts: fetch Monobank's statement";
		wantedBy = [ "timers.target" ];
		timerConfig = {
			OnCalendar = "*:20";
			Persistent = true;
		};
	};
}
