# Route planning for the bicycle. Routes live as GPX in ~/data/maps, which
# syncthing carries to the phones (modules/system/syncthing, folder `maps`).
{ config, lib, pkgs, ... }:

{
	options.dotfiles.maps.enable = lib.mkOption {
		type = lib.types.bool;
		default = config.dotfiles.graphical;
		description = "Offline maps and GPX route planning.";
	};

	config = lib.mkIf config.dotfiles.maps.enable {
		home.packages = with pkgs; [
			# Offline OSM maps with bicycle routing: the quick "how do I get
			# there" answer Google Maps does not give for Kyiv.
			organicmaps
			# Draws and edits routes with elevation and exports them as GPX.
			# Offline routing wants a Routino database built for the region;
			# without one it falls back to the online routers.
			qmapshack
			# Fast GPX viewer with elevation and speed graphs, for checking a
			# planned route or a recorded ride.
			gpxsee
		];
	};
}
