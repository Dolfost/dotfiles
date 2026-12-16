# Hosts only this machine cares about: the lab, reachable from the office LAN
# (10.10.200.x is wifi, 192.168.144.x the wired robot network). Merges into the
# fleet-wide config from modules/user/ssh.
{ config, ... }:

{
	home-manager.users.${config.dotfiles.user}.programs.ssh.settings = {
		"gitlab.priv.prod.app35.org.ua" = {
			User = "git";
			Port = 22;
			IdentityFile = "~/.ssh/lab35-bitbucket";
		};
		"mlpc" = {
			HostName = "10.10.200.48";
			User = "lab35";
		};
		# the boards by their inventory numbers since 2026-12-16 (jet4 -> j1,
		# jet1 -> j5, jet5 -> j104); jet2 / jet3 keep their names
		"j1" = {
			# the Orin Nano Super booted from its microSD (Jetson Linux R39.2.1 via
			# the ISO, 2026-11-30), the flight controller on its UART; also
			# 192.168.145.8 for the cameras. Was jet4.
			HostName = "192.168.144.40";
			User = "jetson";
		};
		"j5" = {
			# the first Orin (192.168.145.231 for the cameras as well). Was jet1.
			HostName = "192.168.144.231";
			User = "jetson";
		};
		"j104" = {
			# the second Orin Nano Super (a copy of j1's microSD system, 2026-12-16):
			# ROS domain 4, 192.168.144.50 and 192.168.145.50 on the wire
			# (10.10.200.x by DHCP from the lab router as well), preset garda-j104.
			# Was jet5 for an afternoon.
			HostName = "192.168.144.50";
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
