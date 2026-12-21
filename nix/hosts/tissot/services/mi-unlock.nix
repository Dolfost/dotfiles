# Mi unlock: applies for the POCO X7 Pro's bootloader unlock permission the
# moment Xiaomi's daily quota opens. Temporary: delete this file and its
# import once the phone is unlocked.
#
# HyperOS unlocks only for an account that was granted the permission in the
# Xiaomi Community app, the grants are counted per day, and the count is used
# up within a second of 00:00 Beijing time (18:00 here in winter, 19:00 in
# summer). ./mi-unlock.py sends what the app's "Apply for unlocking" button
# sends at that moment, by its own measure of the clock and of the way to the
# server. It runs here because the phone is awake at that hour and on the
# home line, the address Xiaomi already knows the account by: it holds back
# an account that turns up from a new network.
#
# One thing lives on the phone and not in this repository:
#   ~/.config/mi-unlock/session.json   the Xiaomi account's session (0600),
#                                      from signing in once:
#                                      ssh -t -p 2222 dtissot mi-unlock login
#
# The timer fires every day until the permission is there; each run says how
# it went through ntfy (topic `claude`). Granted, it leaves a mark and the
# unit no longer starts. The unlocking itself is done by hand after that.
#
#   mi-unlock state                    what Xiaomi says about the account
#   journalctl -u mi-unlock            the runs: timing and answers
#   systemctl list-timers mi-unlock    the next one
{ config, pkgs, ... }:

let
	user = config.dotfiles.user;
	home = "/home/${user}";
	granted = "${home}/.local/state/mi-unlock/granted";

	mi-unlock = pkgs.writers.writePython3Bin "mi-unlock" {
		libraries = [ pkgs.python3Packages.requests ];
		doCheck = false;
	} (builtins.readFile ./mi-unlock.py);
in
{
	environment.systemPackages = [ mi-unlock ];

	systemd.services.mi-unlock = {
		description = "Apply for Xiaomi's bootloader unlock permission";
		after = [ "network-online.target" ];
		wants = [ "network-online.target" ];
		# Not restarted by a rebuild while it waits for the hour.
		restartIfChanged = false;
		unitConfig.ConditionPathExists = "!${granted}";
		path = [ "/run/current-system/sw" ];
		environment = {
			MI_UNLOCK_GRANTED = granted;
			MI_UNLOCK_NOTIFY = "ntfy-cmd claude";
		};
		serviceConfig = {
			Type = "oneshot";
			User = user;
			Group = "users";
			ExecStart = "${mi-unlock}/bin/mi-unlock apply";
			TimeoutStartSec = "30min";
		};
	};

	# 00:00 in Beijing, whatever the season here. Five minutes early: the run
	# signs in, checks the account and the clock, and waits out the rest.
	systemd.timers.mi-unlock = {
		description = "Apply for Xiaomi's bootloader unlock permission";
		wantedBy = [ "timers.target" ];
		timerConfig = {
			OnCalendar = "*-*-* 23:55:00 Asia/Shanghai";
			AccuracySec = "1s";
		};
	};
}
