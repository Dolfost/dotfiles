# Viewers, players, and the tools that feed them. The CLI tools are
# useful everywhere, headless included — only the viewers are gated.
{ osConfig ? { }, config, lib, pkgs, ... }:

let
	link = config.lib.dotfiles.link;
in
{
	options.dotfiles.media.enable = lib.mkOption {
		type = lib.types.bool;
		default = config.dotfiles.graphical;
		description = "Media viewers and players.";
	};

	options.dotfiles.media.recordDir = lib.mkOption {
		type = lib.types.str;
		default =
			let host = (osConfig.dotfiles.media or { }).recordDir or null;
			in if host == null then "${config.home.homeDirectory}/Videos" else host;
		description = "Where OBS saves recordings. Follows the host's dotfiles.media.recordDir on NixOS.";
	};

	config = lib.mkMerge [
		{
			home.packages = with pkgs; [
				imagemagick
				ffmpeg
				yt-dlp
			];
		}

		(lib.mkIf config.dotfiles.media.enable {
			home.packages = with pkgs; [
				nomacs
				# mpv-webm (W): cut and crop a clip in the player; its settings are
				# in mpv/script-opts/webm.conf. The patch adds an aspect ratio lock
				# (`a`), fit to width (`w`) and mouse dragging to the crop, and an
				# `audio` switch.
				# Upstream has CRLF line endings, the patch is written against LF.
				(mpv.override {
					scripts = [
						(mpvScripts.mpv-webm.overrideAttrs (old: {
							prePatch = (old.prePatch or "") + ''
								sed -i 's/\r$//' src/*.moon
							'';
							patches = (old.patches or [ ]) ++ [ ./mpv-webm-crop-audio.patch ];
						}))
					];
				})
				zathura
				feishin
				gimp
				inkscape
				drawio
				# Screen capture works through the PipeWire portal out of the box; the
				# plugins add per-application audio capture and Vulkan/GL game capture
				# (run the game with `obs-gamecapture` or OBS_VKCAPTURE=1).
				(wrapOBS {
					plugins = with obs-studio-plugins; [
						obs-pipewire-audio-capture
						obs-vkcapture
					];
				})
				remmina
				qbittorrent
			];

			xdg.configFile."zathura" = link "zathura";
			xdg.configFile."mpv" = link "mpv";
			# GIMP's own override hook: a near-black take on its dark theme. Only
			# this file, the rest of the directory is GIMP's mutable state. The
			# directory is named after the minor version, so a 3.2 will want the
			# path bumped. force: the file may already be there from a manual setup.
			xdg.configFile."GIMP/3.0/gimp.css" = link "gimp/gimp.css" // { force = true; };
			# The same for Inkscape: its user stylesheet, near-black panels and
			# fully monochrome icons. The theme it builds on (Adwaita, dark,
			# symbolic icons) is picked in Inkscape's own preferences.
			xdg.configFile."inkscape/ui/user.css" = link "inkscape/user.css" // { force = true; };

			# OBS rewrites its ini wholesale on every settings change, so (like the
			# GSR config in ../gaming) it stays mutable and nix re-pins just the
			# save locations on each switch, in every profile that exists by then.
			# Each substitution is scoped to its ini section so a same-named key
			# appearing elsewhere someday can't be clobbered.
			home.activation.obsRecordDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
				run mkdir -p "${config.dotfiles.media.recordDir}"
				for ini in ${config.xdg.configHome}/obs-studio/basic/profiles/*/basic.ini; do
					[ -e "$ini" ] || continue
					run ${pkgs.gnused}/bin/sed -i \
						-e '/^\[SimpleOutput\]/,/^\[/ s|^FilePath=.*|FilePath=${config.dotfiles.media.recordDir}|' \
						-e '/^\[AdvOut\]/,/^\[/ s|^RecFilePath=.*|RecFilePath=${config.dotfiles.media.recordDir}|' \
						-e '/^\[AdvOut\]/,/^\[/ s|^FFFilePath=.*|FFFilePath=${config.dotfiles.media.recordDir}|' \
						"$ini"
				done
			'';

			# Default handlers (~/.config/mimeapps.list): mpv for video, nomacs for
			# images, zathura for documents, nvim for text.
			xdg.mimeApps = {
				enable = true;
				defaultApplications =
					let
						assign = app: types: lib.genAttrs types (_: app);
					in
					assign "mpv.desktop" [
						"video/mp4"
						"video/x-matroska"
						"video/webm"
						"video/mpeg"
						"video/x-msvideo"
						"video/quicktime"
						"video/x-flv"
						"video/x-ms-wmv"
						"video/ogg"
					]
					// assign "org.nomacs.ImageLounge.desktop" [
						"image/jpeg"
						"image/png"
						"image/gif"
						"image/webp"
						"image/bmp"
						"image/tiff"
						"image/svg+xml"
						"image/avif"
						"image/heif"
					]
					// assign "org.pwmt.zathura.desktop" [
						"application/pdf"
						"application/epub+zip"
					]
					// assign "nvim.desktop" [
						"text/plain"
						"text/markdown"
					]
					// assign "org.qbittorrent.qBittorrent.desktop" [
						"x-scheme-handler/magnet"
						"application/x-bittorrent"
					]
					# carried over from the previously unmanaged mimeapps.list
					// assign "org.telegram.desktop.desktop" [
						"x-scheme-handler/tg"
						"x-scheme-handler/tonsite"
					]
					// assign "claude-code-url-handler.desktop" [
						"x-scheme-handler/claude-cli"
					];
			};
		})
	];
}
