# Hosts only this machine cares about: the lab, reachable from the office LAN
# (10.10.200.x is wifi, 192.168.144.x the wired robot network). Merges into the
# fleet-wide config from modules/user/ssh.
{ config, ... }:

{
	home-manager.users.${config.dotfiles.user}.programs.ssh.settings = {
		"gitlab.priv.prod.app35.org.ua/ter/auf" = {
			HostName = "gitlab.priv.prod.app35.org.ua/ter/auf";
			User = "git";
			Port = 22;
			IdentityFile = "~/.ssh/lab35-bitbucket";
		};
		"mlpc" = {
			HostName = "10.10.200.48";
			User = "lab35";
		};
		"jet1" = {
			HostName = "192.168.144.231";
			User = "jetson";
		};
		"jet2" = {
			HostName = "192.168.144.30";
			User = "jetson";
		};
		"jet3" = {
			HostName = "192.168.144.245";
			User = "jetson";
		};
		"jet4" = {
			# the Orin Nano Super booted from its microSD (Jetson Linux R39.2.1 via
			# the ISO, 2026-11-30): the jet2 board on its own addresses while the
			# NVMe install is kept; also 192.168.145.8 for the cameras
			HostName = "192.168.144.40";
			User = "jetson";
		};
		"jet_default" = {
			HostName = "192.168.144.222";
			User = "jetson";
		};
		"rpi1" = {
			HostName = "192.168.144.70";
			User = "pi";
		};
		"opi1" = {
			HostName = "192.168.144.66";
			User = "orangepi";
		};
		"rpi2" = {
			HostName = "192.168.144.31";
			User = "pi";
		};
		"192.168.144.*" = {
			IdentityFile = "~/.ssh/lab35-ml";
		};
	};
}
