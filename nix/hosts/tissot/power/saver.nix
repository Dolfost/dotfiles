# The inverter rests during an outage. With 230 V up the station burns some
# 40 W on its own, whatever hangs on it: five times what the router and the
# phone draw from its DC side. Only with both AC groups off does it stop,
# so while the grid is gone each is on no longer than it is needed:
#
#   AC 2 (the fridge) is switched off once the fridge is done: its load
#        gone for ac2.idleFor minutes. ac2.every minutes later it is on
#        again for the next run, and so on. A fridge that does not start
#        within ac2.settle minutes of the power (cold enough, or still
#        waiting out its compressor's delay) is taken as done too.
#   AC 1 (aorus and the rest of the desk) is cut once aorus has been down
#        for ac1.downFor minutes (it hibernates by itself two minutes after
#        the screen locks, modules/system/power).
#
# When the grid is back AC 2 comes on at once and AC 1 after ac1.backAfter
# minutes of it, the wait ./notify.nix's Wake-on-LAN has too. A machine that
# lost its standby power does not hear Wake-on-LAN: aorus's firmware is set
# to power on when AC returns, and it resumes from the hibernate. So waking
# it is switching AC 1 on: the Wake button (./elamon.nix) asks for that
# through the flag here, in an outage too, and AC 1 is then left alone for a
# quarter of an hour, for the boot. The packet still goes out, for an aorus
# that sleeps with AC 1 on.
#
# "Down" is what ./dashboard.nix's ssh says, so a machine suspended to RAM
# looks the same as a hibernated one, and would lose its session to the cut.
# aorus never suspends by itself; don't suspend it by hand before an outage.
#
# For something else on AC 1 in an outage, switch it on by hand (Elamon's
# outlets): a group cut here and switched on by someone else is held on, not
# cut again, until it is switched off by hand or the grid is back. aorus
# powers on with it, there is no telling the firmware otherwise, and
# hibernates again by itself two minutes later while its screen stays locked.
#
# For a fridge that must not pause (a hot day, a freezer full of fresh food),
# the "Keep AC 2 on" switch (./elamon.nix, in the station's settings) leaves a
# flag here: while it is there AC 2 is not cycled, and one cut here is switched
# on again at once. It is the fridge's say, not the grid's, so it stays set
# through outages and grid returns until switched off; a reboot of the
# container drops it with the rest of /run.
#
# What was switched off here is marked in /var/lib/ac-saver, so only that is
# switched back on (a group switched off by hand stays off), and a restart
# or a reboot in the middle loses nothing but the fridge's two minutes.
{ config, lib, pkgs, ... }:

let
	user = config.dotfiles.user;
	ac2 = {
		every = 60; # minutes off between the fridge's runs; at least 5, for the compressor
		idleFor = 2; # minutes without its load before the switch
		idleWatts = 20; # at or under this the fridge is not running
		settle = 10; # minutes it has to start in
	};
	ac1 = {
		cut = true;
		downFor = 5; # minutes aorus has been down, on battery, before the cut
		backAfter = 10; # minutes of grid before it is switched on again
		maxWatts = 5; # never cut a group that draws more than this
	};
	tick = 10; # seconds
	runDir = "/run/ac-saver";
	wakeFlag = "${runDir}/wake";
	keepFlag = "${runDir}/keep-ac2";
	aorusState = "/run/ups-state/aorus.yaml";
	tokenFile = config.sops.secrets."ntfy/token".path;

	# For the Wake button: AC 1 on, should it be off.
	ask-ac1 = pkgs.writeShellScript "ac-saver-ask-ac1" ''
		${pkgs.coreutils}/bin/touch ${wakeFlag}
	'';
	# For the Keep AC 2 on switch: `keep-ac2 on|off` sets it, `keep-ac2` alone
	# prints which it is (the switch's state, read as a source of elamond's).
	keep-ac2 = pkgs.writeShellScript "ac-saver-keep-ac2" ''
		case "''${1:-}" in
			on) ${pkgs.coreutils}/bin/touch ${keepFlag} ;;
			off) ${pkgs.coreutils}/bin/rm -f ${keepFlag} ;;
			"") if [ -e ${keepFlag} ]; then echo on; else echo off; fi ;;
			*) echo "keep-ac2: on, off or nothing, not '$1'" >&2; exit 2 ;;
		esac
	'';

	saver = pkgs.writeShellScript "ac-saver" ''
		PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.gnused pkgs.nut pkgs.curl config.services.nutflow.package ]}
		state=/var/lib/ac-saver
		var() { upsc ups@localhost "$1" 2>/dev/null; }
		# switch N on|off: 0 when the station took it.
		switch() { nutflow ctl outlet ups "$1" "$2" >/dev/null 2>&1; }
		say() {
			echo "$1: $2"
			curl -fsS -m 10 -o /dev/null -H "Authorization: Bearer $(cat ${tokenFile})" \
				-H "Title: $1" -H "Priority: low" -H "Tags: zap" -d "$2" http://127.0.0.1:2586/ups || true
		}
		# aorus, as ./dashboard.nix last heard, if that was within the minute.
		aorus() {
			[ -e ${aorusState} ] || { echo unknown; return; }
			[ $(( $(date +%s) - $(stat -c %Y ${aorusState}) )) -le 60 ] || { echo unknown; return; }
			case "$(sed -n 's/^  state: "\(.*\)"$/\1/p' ${aorusState})" in
				up|hibernating) echo up ;;
				down*) echo down ;;
				*) echo unknown ;;
			esac
		}

		# The fridge's run, while AC 2 is on in an outage.
		on_since=""    # since when we have watched it
		idle_since=""  # since when it draws nothing
		ran=""         # it has drawn something
		forget() { on_since=""; idle_since=""; ran=""; }

		down_since=""  # since when aorus is down, without a break
		no_cut_before=0
		while sleep ${toString tick}; do
			now=$(date +%s)
			status=$(var ups.status) || continue
			[ -n "$status" ] || continue

			case "$(aorus)" in
				down) [ -n "$down_since" ] || down_since=$now ;;
				*) down_since="" ;;
			esac

			if [ -e ${wakeFlag} ]; then
				if [ "$(var outlet.1.status)" = off ]; then
					switch 1 on && rm -f ${wakeFlag} $state/ac1-cut && say "AC 1 on" "Asked to wake aorus"
				else
					rm -f ${wakeFlag}
				fi
				down_since=""; no_cut_before=$((now + 900))
			fi

			case " $status " in
			*" OB "*)
				rm -f ${runDir}/grid-since

				case "$(var outlet.2.status)" in
				on)
					# Kept on: not watched, so the switch off starts the fridge's run afresh.
					if [ -e ${keepFlag} ]; then
						forget
					else
						[ -n "$on_since" ] || on_since=$now
						watts=$(var outlet.2.realpower)
						if [ -n "$watts" ]; then
							if [ "''${watts%.*}" -gt ${toString ac2.idleWatts} ]; then
								ran=1; idle_since=""
							elif [ -z "$idle_since" ]; then
								idle_since=$now
							fi
						fi
						over=""
						if [ -n "$ran" ]; then
							[ -n "$idle_since" ] && [ $((now - idle_since)) -ge ${toString (ac2.idleFor * 60)} ] && over=1
						else
							[ $((now - on_since)) -ge ${toString (ac2.settle * 60)} ] && over=1
						fi
						if [ -n "$over" ] && switch 2 off; then
							echo "$now" > $state/ac2-cut
							echo "AC 2 off for ${toString ac2.every} min''${ran:+, the fridge is done}"
							forget
						fi
					fi
					;;
				off)
					forget
					# Ours to switch back on only if it was ours to switch off.
					if [ -e $state/ac2-cut ]; then
						at=$(cat $state/ac2-cut); [ -n "$at" ] || at=$now
						if [ -e ${keepFlag} ]; then
							switch 2 on && rm -f $state/ac2-cut && echo "AC 2 on, kept on"
						elif [ $((now - at)) -ge ${toString (ac2.every * 60)} ]; then
							switch 2 on && rm -f $state/ac2-cut && echo "AC 2 on, for the fridge"
						fi
					fi
					;;
				esac

				# AC 1 by hand. On, a minute or more after the cut (the station is
				# that slow to say so at most): held. Off again: as if cut here,
				# so the grid brings it back.
				case "$(var outlet.1.status)" in
				on)
					if [ -e $state/ac1-cut ] && [ $((now - $(stat -c %Y $state/ac1-cut))) -ge 60 ]; then
						rm -f $state/ac1-cut; touch $state/ac1-held
						echo "AC 1 switched on by hand: held on"
					fi
					;;
				off)
					if [ -e $state/ac1-held ]; then
						rm -f $state/ac1-held; touch $state/ac1-cut
						echo "AC 1 switched off by hand: no longer held"
					fi
					;;
				esac

				${lib.optionalString ac1.cut ''
					if [ ! -e $state/ac1-held ] && [ -n "$down_since" ] && [ $((now - down_since)) -ge ${toString (ac1.downFor * 60)} ] \
						&& [ "$now" -ge "$no_cut_before" ] && [ "$(var outlet.1.status)" = on ]; then
						watts=$(var outlet.1.realpower)
						if [ -n "$watts" ] && [ "''${watts%.*}" -le ${toString ac1.maxWatts} ]; then
							switch 1 off && touch $state/ac1-cut \
								&& say "AC 1 off" "aorus is down: the inverter now runs only for the fridge"
						fi
					fi
				''}
				;;
			*" OL "*)
				[ -e ${runDir}/grid-since ] || echo "$now" > ${runDir}/grid-since
				since=$(cat ${runDir}/grid-since)
				forget
				rm -f $state/ac1-held

				if [ -e $state/ac2-cut ]; then
					switch 2 on && rm -f $state/ac2-cut
				fi
				if [ -e $state/ac1-cut ] && [ $((now - since)) -ge ${toString (ac1.backAfter * 60)} ]; then
					switch 1 on && rm -f $state/ac1-cut && say "AC 1 on" "The grid is back: aorus powers on" \
						&& { down_since=""; no_cut_before=$((now + 900)); }
				fi
				;;
			esac
		done
	'';
in
{
	assertions = [{
		assertion = ac2.every >= 5;
		message = "hosts/tissot/power/saver: a compressor wants at least 5 minutes off before it starts again.";
	}];

	_module.args.acSaver = { inherit ask-ac1 keep-ac2; };

	# The flags are the Wake button's and the Keep switch's to leave, so ours to write.
	systemd.tmpfiles.rules = [ "d ${runDir} 0775 root ${config.users.users.${user}.group} -" ];

	systemd.services.ac-saver = {
		description = "Rest the EcoFlow's inverter during an outage";
		wantedBy = [ "multi-user.target" ];
		after = [ "nutflow.service" ];
		serviceConfig = {
			ExecStart = saver;
			StateDirectory = "ac-saver";
			Restart = "always";
			RestartSec = 10;
		};
	};
}
