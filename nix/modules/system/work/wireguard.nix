# Peers: generate a key on the device (air/daemon/share/air/system/wireguard/
# install.sh in the auf repo, deployed under share/air/, prints it) and add it
# here with the next 10.144.0.x/32. Keys live in sops (nix/secrets.yaml ->
# wg_skypulse/*):
{ config, pkgs, ... }:
let
	# the TID port registered on units
	wg_port = 55555;
in
{
	environment.systemPackages = [ pkgs.wireguard-tools ];

	sops.secrets."wg_skypulse/loq_key" = { };

	# Fast DDS speaks on 7400 + 250 x <ROS domain> .. +249 (default.nix opens
	# domains 0-2); the fleet grew past that: jet3 on domain 3 (skypulse2) and
	# j104 on domain 4 (2026-12-16: the station discovered it from its beacon
	# and then saw none of its nodes - `ros2 node list` on domain 4 showed
	# only the station itself while domain 2 listed j1's). Domains 3-9.
	networking.firewall.allowedUDPPortRanges = [
		{ from = 8150; to = 9899; }
	];
	networking.firewall.allowedUDPPorts = [
		5600    # radio video output (RTP) -> ground app: the air unit's first static URL
		wg_port # wireguard through the radio's TID
		55556   # TIDs the board's udp relays push a mount's RTP on (camera_manager
		55557   # broadcast.relays tid1 / tid2): the station's radio node receives on the same port
		14550   # the ground unit delivers the air unit's TELEM (MAVLink) here; the router node's mavlink route copies it to the pilot
		14551   # the router node's second MAVLink port, for a ground control station that talks to the station
	];
	# the station's own RTSP server for the pilot's computer (ground_gui:
	# config/skypulse/ground.yaml serve_port / serve_addresses, --serve-rtsp, the
	# Router tab), TCP interleaved only
	networking.firewall.allowedTCPPorts = [ 8554 ];
	# the tunnel itself is trusted end to end (daemon TCP 35353, ssh, ...)
	networking.firewall.trustedInterfaces = [ "wg-sky" ];

	networking.wireguard.interfaces.wg-sky = {
		ips = [ "10.144.0.1/24" ];
		listenPort = wg_port;
		mtu = 1300; # the radio drops datagrams near full size (vendor example)
		privateKeyFile = config.sops.secrets."wg_skypulse/loq_key".path;
		peers = [
			{
				# jet2 (192.168.144.30) on the first SkyPulse pair. The board was
				# replaced on 2026-11-26 (the old one's NVMe died): new key, same
				# addresses; the old key was WOi3aHI/B3VQ1yRQQ5giOGs3+OsaCqFNA2IJALujACQ=.
				publicKey = "Dyz296844awZlAn8ElnlOFdrNaL6xcRr8Cz9x/3y4QY=";
				allowedIPs = [ "10.144.0.2/32" ];
				endpoint = "192.168.144.2:${toString wg_port}";
				persistentKeepalive = 2; # the ground unit forwards our uplink only while we keep talking to it (2026-11-18: 15 s left it dead most of the time)
			}
			{
				# jet3, the air test stand on the second SkyPulse pair (auf preset
				# skypulse2, 2026-11-25). Both pairs keep the factory addresses (air
				# unit .1, ground unit .2), so only one pair can be on the lab LAN at a
				# time; the tunnel to jet3 handshook through the second pair on 11-25.
				publicKey = "E3WEhbN5WYeXaehW9HFE1tW92JsuQIDGFxScBeyg1mM=";
				allowedIPs = [ "10.144.0.3/32" ];
				endpoint = "192.168.144.2:${toString wg_port}";
				persistentKeepalive = 2;
			}
			{
				# jet4 (192.168.144.40): the jet2 board booted from its microSD
				# (Jetson Linux R39.2.1 from the ISO, 2026-11-30), kept apart from the
				# NVMe install's identity while both exist; ssh alias jet4.
				publicKey = "YSmshhDIRnkaT2FXYf/ON67cMo4O336iLNMkUbQGH24=";
				allowedIPs = [ "10.144.0.4/32" ];
				endpoint = "192.168.144.2:${toString wg_port}";
				persistentKeepalive = 2;
			}
		];
	};
}
