# Route planning for the bicycle. Routes live as GPX in ~/data/maps, which
# syncthing carries to the phones (modules/system/syncthing, folder `maps`).
{ config, lib, pkgs, ... }:

let
	cfg = config.dotfiles.maps;

	brouter = pkgs.callPackage ../../../packages/brouter.nix { };
	# Routing data and hand-written profiles: outside ~/data/maps so syncthing
	# does not push them to the phones.
	brouterData = "${config.xdg.dataHome}/brouter";
	# Shown in QMapShack's profile dropdown, in this order; names of
	# share/brouter/profiles2/*.brf in the package.
	brouterProfiles = [ "trekking" "fastbike" "fastbike-lowtraffic" "gravel" "mtb" "shortest" ];

	# brouter.de regenerates the segments from OSM weekly, so they cannot be
	# pinned by hash; fetch whatever is newer than what is on disk.
	brouterSegments = pkgs.writeShellScript "brouter-segments" ''
		set -eu
		dir=${brouterData}/segments4
		mkdir -p "$dir"
		for tile in ${lib.escapeShellArgs cfg.brouterTiles}; do
			rm -f "$dir/$tile.rd5.part"
			${pkgs.curl}/bin/curl --fail --silent --show-error --location \
				--retry 5 --retry-all-errors --retry-delay 30 \
				--time-cond "$dir/$tile.rd5" --remote-time \
				--output "$dir/$tile.rd5.part" \
				"https://brouter.de/brouter/segments4/$tile.rd5"
			# Nothing is written when the copy on disk is still current.
			if [ -s "$dir/$tile.rd5.part" ]; then
				mv "$dir/$tile.rd5.part" "$dir/$tile.rd5"
				echo "updated $tile"
			fi
		done
	'';
in
{
	options.dotfiles.maps = {
		enable = lib.mkOption {
			type = lib.types.bool;
			default = config.dotfiles.graphical;
			description = "Offline maps and GPX route planning.";
		};

		brouterTiles = lib.mkOption {
			type = lib.types.listOf lib.types.str;
			# Kyiv sits in the corner of E30_N50, 35 km from the tile to the
			# west and 50 km from the ones to the south.
			default = [ "E30_N50" "E25_N50" "E30_N45" "E25_N45" ];
			description = ''
				BRouter routing data to keep for offline routing: 5x5 degree
				tiles named by their south-west corner, as listed on
				https://brouter.de/brouter/segments4/. A route can only cross
				tiles that are present.
			'';
		};
	};

	config = lib.mkIf cfg.enable {
		home.packages = with pkgs; [
			# Offline OSM maps with bicycle routing: the quick "how do I get
			# there" answer Google Maps does not give for Kyiv.
			organicmaps
			# Draws and edits routes with elevation and exports them as GPX.
			# Routes offline through a local BRouter, set up below.
			qmapshack
			# Fast GPX viewer with elevation and speed graphs, for checking a
			# planned route or a recorded ride.
			gpxsee
		];

		# QMapShack rewrites its config wholesale on exit, so (like the OBS ini
		# in ../media) it stays mutable and nix re-pins just the BRouter setup
		# on each switch: what its setup wizard would otherwise download and
		# write. QMapShack starts the server itself when a route is calculated.
		# A QMapShack that is running during the switch writes its old
		# settings back when it quits.
		home.activation.qmapshackBrouter = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
			run mkdir -p ${brouterData}/segments4 ${brouterData}/customprofiles
			run ${pkgs.python3}/bin/python3 -I ${./qmapshack-brouter.py} \
				${config.xdg.configHome}/QLandkarte/QMapShack.conf \
				${lib.concatStringsSep "," brouterProfiles} \
				installMode=local \
				localDir=${brouter}/share/brouter \
				localBRouterJar=brouter.jar \
				localProfileDir=profiles2 \
				localJava=${pkgs.jre_headless}/bin/java \
				localSegmentsDir=${brouterData}/segments4 \
				localCustomProfileDir=${brouterData}/customprofiles
		'';

		systemd.user.services.brouter-segments = {
			Unit.Description = "Fetch BRouter routing data";
			Service = {
				Type = "oneshot";
				ExecStart = "${brouterSegments}";
			};
		};

		systemd.user.timers.brouter-segments = {
			Unit.Description = "Fetch BRouter routing data";
			Timer = {
				# Shortly after login, which also covers the first switch that
				# brings this in, then weekly for a session that stays up.
				OnStartupSec = "2min";
				OnUnitActiveSec = "1w";
			};
			Install.WantedBy = [ "timers.target" ];
		};
	};
}
