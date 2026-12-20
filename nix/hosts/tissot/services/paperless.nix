# Paperless: the document archive (scans, receipts, contracts), as
# https://paperless.<tailnet> (../tailscale). Here rather than on aorus so it
# is up when the desktop is not. Loopback only, tailscale serve is the one
# way in; the accounts are Paperless's own.
#
# From nixpkgs-unstable, module and package both: 26.05 has Paperless 2.x and
# the archive that moved here from aorus was already a 3.x database, which
# does not go back. Drop the two unstable lines once the release has 3.x.
#
# Everything it keeps is under ~/data/paperless, as the user, so Syncthing
# can drop scans into consume/ and the backup is his to read:
#   data.sqlite3, index/   the database and the search index
#   media/                 the documents (originals and the OCR'd archive)
#   consume/               a file put here is imported and removed
#
# consume/ is the Syncthing folder `scans` (../syncthing), shared with the
# Android phone: a scanner app saves a PDF there, Syncthing brings it over
# whenever it can, and the file vanishing from the phone is the receipt. A
# subfolder is a tag: consume/work/x.pdf arrives tagged `work`.
#
# The whole archive is exported nightly to the SD card, a copy that survives
# the phone's flash, and from there Syncthing (`paperless-backup`) takes it
# to aorus. The export sits a level below the synced folder because the
# exporter deletes what it did not write, Syncthing's marker included.
# Restore into an empty instance of the same version:
#   sudo paperless-manage document_importer ~/storage/paperless-backup/export
#
# What Claude's receipts tool on aorus (modules/user/receipts) relies on is
# made by hand in Paperless, and travels with the export, not with this file:
#   the workflow "Scans to inbox"   tags what comes through consume/ `inbox`
#   the workflow "Inbox tag gives   takes the owner off a document tagged
#   the document to Claude"         `inbox` in the browser, so claude sees it
#   the tags inbox, review, work   and the types Receipt and Invoice, ownerless
#   the custom fields               amount (monetary), category (select)
#   the account claude              group agents: no admin, no login, sees
#                                   only documents without an owner
#
#   sudo paperless-manage <command>    Django's manage.py, as the service
{ config, pkgs, inputs, ... }:

let
	user = config.dotfiles.user;
	dir = "/home/${user}/data/paperless";
	backup = "/home/${user}/storage/paperless-backup";
	unstable = import inputs.nixpkgs-unstable {
		system = pkgs.stdenv.hostPlatform.system;
	};
in
{
	disabledModules = [ "services/misc/paperless.nix" ];
	imports = [ "${inputs.nixpkgs-unstable}/nixos/modules/services/misc/paperless.nix" ];

	services.paperless = {
		enable = true;
		package = unstable.paperless-ngx;
		inherit user;
		group = "users";
		dataDir = dir;
		address = "127.0.0.1";
		port = 28981;
		# All of tesseract's languages, not just the three below: a narrower
		# list is a tesseract of our own, and it, ocrmypdf and Paperless would
		# then build on the phone instead of coming from the cache.
		tesseractLanguages = null;
		settings = {
			PAPERLESS_URL = "https://paperless.faun-castor.ts.net";
			PAPERLESS_OCR_LANGUAGE = "eng+ukr+rus";
			# Eight slow cores and 3.5 GB shared with everything else: one
			# document at a time, on two cores, and one web worker.
			PAPERLESS_TASK_WORKERS = 1;
			PAPERLESS_THREADS_PER_WORKER = 2;
			PAPERLESS_WEBSERVER_WORKERS = 1;
			PAPERLESS_CONSUMER_RECURSIVE = true;
			PAPERLESS_CONSUMER_SUBDIRS_AS_TAGS = true;
			# What Syncthing writes while a file is still arriving.
			PAPERLESS_CONSUMER_IGNORE_PATTERNS = [ "^\\.syncthing\\..*" "^~syncthing~.*" ".*\\.tmp$" ];
		};
		exporter = {
			enable = true;
			directory = backup + "/export";
			onCalendar = "04:00:00";
		};
	};

	# The tags there are to pick from on the phone. Paperless removes the file
	# it has imported, not the folder it was in.
	systemd.tmpfiles.settings."20-paperless-scans" = {
		"${dir}/consume/work".d = { inherit user; group = "users"; mode = "0755"; };
	};

	# No card, no export, rather than an export onto the internal flash under
	# the mount point. The folder is made here, not by tmpfiles, for the same
	# reason.
	systemd.services.paperless-exporter = {
		unitConfig.RequiresMountsFor = "/home/${user}/storage";
		preStart = "mkdir -p ${backup}/export";
	};

	# The scheduler runs the database migrations before it starts, and the
	# web server and the consumer wait for it. Here Django takes 40 s just to
	# come up with nothing to migrate, and the first run went over systemd's
	# 90 s, which fails all three.
	systemd.services.paperless-scheduler.serviceConfig.TimeoutStartSec = 600;
}
