# Wiki: the homelab's memory (devices, layout, equipment, inventory) as a
# SilverBullet space, https://wiki.<tailnet> (../tailscale). The space is a
# folder of plain markdown, ~/data/wiki, so it has two ways in: the browser,
# and Claude Code's wiki skill (claude/skills/wiki), which edits the files
# over ssh. SilverBullet keeps no database of its own on the server; what is
# in the folder is all there is.
#
# Loopback only, tailscale serve is the one way in. The tailnet has other
# people on it, so there is a login as well, user:password in sops:
#   sops set nix/secrets-tissot.yaml '["wiki"]["user"]' '"vladyslav:..."'
#
# The folder is also a git repository for history: the skill commits what it
# changes, and wiki-commit picks up what was edited in the browser, hourly.
{ config, pkgs, ... }:

let
	user = config.dotfiles.user;
	space = "/home/${user}/data/wiki";
in
{
	sops.secrets."wiki/user" = { };
	sops.templates."wiki-env".content = ''
		SB_USER=${config.sops.placeholder."wiki/user"}
	'';

	services.silverbullet = {
		enable = true;
		inherit user;
		group = "users";
		spaceDir = space;
		listenPort = 3000;
		envFile = config.sops.templates."wiki-env".path;
	};

	# A page may otherwise run shell commands on the server, as a user with
	# passwordless sudo.
	systemd.services.silverbullet.environment.SB_SHELL_BACKEND = "off";

	systemd.services.wiki-commit = {
		description = "Commit browser edits of the wiki";
		after = [ "silverbullet.service" ];
		startAt = "hourly";
		path = [ pkgs.git ];
		serviceConfig = {
			Type = "oneshot";
			User = user;
			WorkingDirectory = space;
		};
		script = ''
			[ -d .git ] || git init -q -b main
			git add -A
			git diff --cached --quiet \
				|| git -c user.name=wiki -c user.email=wiki@tissot commit -q -m "Browser edits"
		'';
	};
}
