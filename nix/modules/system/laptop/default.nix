# Sleep and battery for a laptop. The rule: on the charger it never sleeps by
# itself - lid closed or idle changes nothing - and only the power key puts it
# to sleep. On battery it sleeps on lid close and after half an hour idle (the
# listener in hypr/hypridle.conf, which checks the AC state itself). Sleep is
# suspend-then-hibernate: RAM first, and after HibernateDelaySec it writes to
# the swap partition and powers off, so a forgotten lid does not drain the
# battery. Resume needs boot.resumeDevice, taken from the first swap device.
#
# The idle sleep is the exception, because it is what a power outage ends in
# and the machine is to be back when the charger is: sleep-until-charger
# below. The firmware has no wake-on-AC (the ACPI wake list has only lid,
# power key, USB and the NIC), so the machine looks for the charger itself:
# it sleeps in RAM and an RTC alarm wakes it every sleepPoll seconds for a
# look. Charger back, or someone at the keys: it stays up. A lid closed or
# the power key pressed by hand is not waited out this way and stays asleep.
#
# NVIDIA: the driver's suspend/resume units save video memory across sleep;
# without them hybrid laptops come back to a black screen. Fine-grained runtime
# power management (dGPU off when idle) is left out - it needs PRIME offload
# bus ids, per-host tuning not done yet.
#
# Battery: Lenovo's conservation mode caps the charge around 60% for a machine
# that lives on the charger; `conserve off` before a trip, `conserve on` after.
{ config, lib, pkgs, ... }:

let
swap = lib.findFirst (sd: sd ? device) null config.swapDevices;
ideapad = "/sys/bus/platform/devices/VPC2004:00/conservation_mode";
systemctl = "${config.systemd.package}/bin/systemctl";
wait = {
	grace = 60; # seconds off the charger before an idle machine sleeps: a blip or a replugged cable is not an outage
	sleepPoll = 600; # seconds asleep between two looks at the charger
	settle = 20; # seconds awake for a look: the resume finishes and the EC reports the charger
	hibernateBelow = 20; # percent of battery left: stop waiting, hibernate; from there only the power key wakes it
	giveUpAfter = 12 * 3600; # seconds of waiting before the same
};
since = "/run/sleep-until-charger.since";
in
{
	assertions = [{
		assertion = swap != null;
		message = "modules/system/laptop: suspend-then-hibernate needs a swap partition in swapDevices.";
	}];

	boot.resumeDevice = lib.mkDefault swap.device;
	systemd.sleep.settings.Sleep.HibernateDelaySec = "2h";

	services.logind.settings.Login = {
		HandleLidSwitch = "suspend-then-hibernate";
		HandleLidSwitchExternalPower = "ignore";
		HandleLidSwitchDocked = "ignore";
		HandlePowerKey = "suspend-then-hibernate";
		HandlePowerKeyLongPress = "poweroff";
	};

	hardware.nvidia.powerManagement.enable =
		lib.mkIf (lib.elem "nvidia" config.services.xserver.videoDrivers) true;

	# One look at the charger, then back to sleep; the timer is the alarm that
	# wakes the machine for the next one. Started three ways: by hypridle after
	# half an hour idle on battery, by udev when the charger goes away (the
	# listener fires once per idle period, so one that already fired on the
	# charger would never sleep the machine), and by its own timer. "Idle" is
	# hypridle's flag (hypr/hypridle.conf), which any input removes: that is
	# also how someone waking the machine by hand ends the wait.
	systemd.services.sleep-until-charger = {
		description = "Sleep an idle machine on battery until the charger is back";
		path = [ pkgs.coreutils pkgs.gnugrep ];
		serviceConfig = {
			Type = "oneshot";
			ExecStart = pkgs.writeShellScript "sleep-until-charger" ''
				charger() { grep -qs 1 /sys/class/power_supply/AC*/online; }
				idle() {
					for flag in /run/user/*/hypridle-long-idle; do
						[ -e "$flag" ] && return 0
					done
					return 1
				}
				if [ -e ${since} ]; then sleep ${toString wait.settle}; else sleep ${toString wait.grace}; fi
				if charger || ! idle; then
					rm -f ${since}
					exit 0
				fi
				[ -e ${since} ] || date +%s > ${since}
				charge=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | sort -n | head -n 1)
				if [ "''${charge:-100}" -le ${toString wait.hibernateBelow} ] ||
					[ $(( $(date +%s) - $(cat ${since}) )) -ge ${toString wait.giveUpAfter} ]; then
					rm -f ${since}
					exec ${systemctl} hibernate
				fi
				${systemctl} restart sleep-until-charger.timer
				exec ${systemctl} suspend
			'';
		};
	};
	# WakeSystem: counted on the RTC, through the sleep, and it ends the sleep.
	systemd.timers.sleep-until-charger = {
		description = "Wake up for a look at the charger";
		timerConfig = {
			OnActiveSec = wait.sleepPoll;
			WakeSystem = true;
			AccuracySec = "1s";
		};
	};
	# hypridle runs as the user and starts the unit by name.
	security.polkit.extraConfig = ''
		polkit.addRule(function(action, subject) {
			if (action.id == "org.freedesktop.systemd1.manage-units" &&
				action.lookup("unit") == "sleep-until-charger.service" &&
				action.lookup("verb") == "start" &&
				subject.user == "${config.dotfiles.user}") {
				return polkit.Result.YES;
			}
		});
	'';

	# Low battery, said out loud: a notification at 20% and a critical one,
	# which swaync keeps on screen, at 10%. Nothing more: the danger level
	# (-d), where batsignal would run a command, is off, sleeping is the
	# business of the units above. Here and not in the home modules because
	# this file is what a host with a battery imports. GNOME warns by itself,
	# so the unit is for the Hyprland session only.
	home-manager.users.${config.dotfiles.user} = {
		services.batsignal = {
			enable = true;
			extraArgs = [ "-w" "20" "-c" "10" "-d" "0" ];
		};
		systemd.user.services.batsignal.Unit.ConditionEnvironment = "XDG_CURRENT_DESKTOP=Hyprland";
	};

# The attribute appears when ideapad_acpi binds, hence bind as well as add.
# The second rule: a mains supply reporting offline starts the unit above.
	services.udev.extraRules = ''
		ACTION=="add|bind", SUBSYSTEM=="platform", KERNEL=="VPC2004:00", ATTR{conservation_mode}="1"
		ACTION=="change", SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ATTR{online}=="0", RUN+="${systemctl} start --no-block sleep-until-charger.service"
		'';
	environment.systemPackages = [
		(pkgs.writeShellScriptBin "conserve" ''
		 case "''${1:-status}" in
		 on)  echo 1 | sudo tee ${ideapad} >/dev/null ;;
	off) echo 0 | sudo tee ${ideapad} >/dev/null ;;
	status) ;;
	*) echo "usage: conserve [on|off|status]" >&2; exit 2 ;;
	esac
		 case "$(cat ${ideapad})" in
		1) echo "conservation mode on: charge capped" ;;
		0) echo "conservation mode off: full charge" ;;
		esac
			'')
	];
}
