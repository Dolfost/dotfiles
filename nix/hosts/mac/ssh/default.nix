# Hosts only this machine cares about: the lab as it is reached from the
# office wifi (10.10.200.x), and loq when it is there or in the dorm. Merges
# into the fleet-wide config from modules/user/ssh. Taken over from the
# ~/.ssh/config the Mac had before it was generated.
{ config, ... }:

let
	lab = address: user: {
		HostName = address;
		User = user;
		IdentityFile = "~/.ssh/lab35-ml";
	};
	rasp = address: {
		HostName = address;
		User = "admin";
		IdentityFile = "~/.ssh/lab35-rasp";
	};
	loq = address: {
		HostName = address;
		IdentityFile = "~/.ssh/home";
	};
in
{
	home-manager.users.${config.dotfiles.user}.programs.ssh.settings = {
		# The lab's Bitbucket, by address.
		"100.88.230.160" = {
			User = "git";
			Port = 7999;
			IdentityFile = "~/.ssh/lab35-bitbucket";
		};

		"mlpc" = lab "10.10.200.48" "lab35";
		"zbook" = lab "10.10.200.72" "dolf";
		"jet" = lab "10.10.200.67" "jetson";
		"jetw" = lab "10.10.200.112" "jetson";
		"jet2" = lab "10.10.200.244" "jetson";
		"jet2w" = lab "10.10.200.61" "jetson";
		"raspw" = rasp "10.10.200.95";
		"drone" = rasp "192.168.144.22";

		"lab-loq" = loq "10.10.200.56";
		"lab-loqw" = loq "10.10.200.60";
		"dorm-loq" = loq "dorm" // { Port = 222; };
	};
}
