# Elamon (github:Elaizes/elamon): the EcoFlow and aorus in the Elamon app
# on Android, and in a browser as https://dash.<tailnet> (elamond's own web
# page behind a Tailscale service, ../tailscale; it took OliveTin's place).
# elamond is a user service (ours, lingering), on :47823 for paired phones
# and browsers only (open on the host too, pmos/etc/nftables.d):
# `elamond pair` here prints the QR code, and the code a browser asks for.
#
# The phone is a small headless box that looks after other machines, so
# the app shows those and next to nothing of the phone itself. Three tabs,
# and no dashboards but theirs:
#   EcoFlow  everything of the station. It is elamond's standard UPS
#            dashboard (the status, a timeline of the outages, the outlets,
#            graphs that reach back, filled from upst's recorder for the
#            time before elamond, the switches and settings) with the
#            voltages over time added, and without the
#            solar inputs, which nothing is plugged into.
#   aorus    whether it is up, on what power and whether it may hibernate,
#            what it draws, and what there is to do about it: wake, keep
#            awake, hibernate (./dashboard.nix's script and ssh
#            identity, as olivetin).
#   Control  the phone in four lines, and the log of what phones did.
#
# elamond reads the station from nutflow like any NUT client, and may
# switch and set exactly what ./dashboard.nix lists (nutflow's
# control.allow there): both AC groups, USB, the beeper, the charge limits,
# the charging power and the screen. 12 V (the router) stays out of reach.
# Among the outlets' switches is one of ours, "Keep AC 2 on": ./saver.nix's
# flag, set and read through its script (an action, and a source for the
# switch's state).
# It logs in to nutflow as the NUT user elamon, whose
# password is made here on first boot and never leaves the phone.
{ config, inputs, lib, pkgs, dashboardScripts, acSaver, ... }:

let
	facts = import ../../../facts.nix;
	user = config.dotfiles.user;
	# What phones may run on the station: ./dashboard.nix's controlAllow.
	allowed = config.services.nutflow.settings.control.allow;
	split = lib.partition (lib.hasPrefix "experimental.") allowed;
	nutflowPassword = "/var/lib/secrets/nut-elamon"; # root's, for nutflow
	elamonPassword = "/var/lib/elamon/nut.password"; # ours, for elamond
	sudo = "/run/wrappers/bin/sudo";
	aorus = word: [ sudo "-n" "-u" "olivetin" "${dashboardScripts.aorus-remote}" word ];
	button = action: label: icon: { type = "button"; inherit action label icon; };
	# aorus.yaml of ./dashboard.nix, and the units that show it in the app
	# (below): the link each is the unit of, and what its state reads as.
	aorusState = "/run/ups-state/aorus.yaml";
	marks = {
		up = { unit = "aorus-up.service"; label = "aorus"; active = "Up"; inactive = "Down (hibernated or off)"; warn = "inactive"; };
		battery = { unit = "aorus-on-battery.service"; label = "Power source"; active = "Battery"; inactive = "Grid"; warn = "active"; };
		hibernate = { unit = "aorus-auto-hibernate.service"; label = "Auto-hibernate"; active = "On"; inactive = "Held"; warn = "inactive"; };
	};
	mark = id: m: {
		id = "mark_${id}"; type = "status"; value = "link.aorus_${id}.unit_state"; inherit (m) label;
		map = { inherit (m) active inactive; }; levels.${m.warn} = "warning";
	};

	# elamond's standard dashboards, as it starts with them.
	standard = config.services.elamond.defaults.dashboards;
	# Its UPS dashboard is one per source ({item}); here it is the EcoFlow's.
	forEco = v:
		if lib.isString v then lib.replaceStrings [ "{item}" ] [ "eco" ] v
		else if lib.isList v then map forEco v
		else if lib.isAttrs v then lib.mapAttrs (_: forEco) v
		else v;
	# Left out: the solar inputs, and the settings the station has that
	# phones may not change (they would be left out anyway).
	unused = [ "solar" "solar1" "solar2" "xboost" "ac_timeout" ];
	trim = widgets: map
		(orig: let w = replace.${orig.id or ""} or orig; in
			w // (tweak.${w.id or ""} or { }) // lib.optionalAttrs (w ? widgets) { widgets = trim w.widgets ++ (extra.${w.id or ""} or [ ]); })
		(lib.filter (w: !lib.elem (w.id or "") unused) widgets);
	# Put in place of the standard one, by id. The outlets: the standard group
	# repeats one switch for every outlet nutflow lets be switched, and
	# anything added to it would be repeated too, so it is written out: the
	# three groups ./dashboard.nix allows (the USB ports are one switch to the
	# station), with the Keep switch under AC 2, whose outage cycling it stops.
	outlet = n: label: { id = "outlet_${toString n}"; type = "toggle"; inherit label;
		value = "eco.outlet.${toString n}.status"; action = "nut.command.eco"; param = "cmd";
		on = "outlet.${toString n}.load.on"; off = "outlet.${toString n}.load.off";
		map = { on = "outlet.${toString n}.load.on"; off = "outlet.${toString n}.load.off"; }; };
	replace.switches = {
		id = "switches"; type = "group"; label = "Outlets"; icon = "power"; collapsed = true;
		widgets = [
			(outlet 1 "AC 1 · aorus and the desk")
			(outlet 2 "AC 2 · the fridge")
			# ./saver.nix leaves AC 2 alone in an outage while this is on.
			{ id = "ac2_keep"; type = "toggle"; label = "Keep AC 2 on in an outage"; icon = "power";
				value = "saver.text"; action = "ac2-keep"; param = "state"; on = "on"; off = "off"; }
			(outlet 3 "USB ports")
		];
	};
	# Changed where they are, by id. (The dashboard editor in the app writes a
	# whole copy of the tab to ~/.config/elamon/elamond.d/zz-editor.toml, which
	# then hides this one; a change made there belongs here instead.)
	tweak.power = { legend = "both"; span = 2; }; # the outage timeline: half a row, each state's time and share
	# Its order, but what is looked at least last: the graphs, the details,
	# then nutflow's buttons and the station's settings. Those and the outlets'
	# switches go one to a row (their labels do not fit two columns).
	last = [ "charge_graph" "watts" "battery_amps" "battery_volts" "volts_in" "volts_out" "details" "nutflow" "station" ];
	# One reading over time, each on a scale of its own: the grid's voltage
	# falls to nothing in an outage, which would flatten the output's beside
	# it, and the battery's amps (negative while it discharges: what the
	# station really takes, its own share included) and volts share no unit.
	volts = id: value: label: color: {
		inherit id label color; type = "graph"; values = [ value ]; when = value;
		labels = [ label ]; colors = [ color ]; icon = "gauge";
	};
	arrange = widgets:
		let
			narrow = [ "switches" "station" ];
			column = w: if lib.elem w.id narrow then w // { widgets = map (s: s // { span = 4; }) w.widgets; } else w;
		in map column (lib.filter (w: !lib.elem w.id last) widgets
			++ map (id: lib.findFirst (w: w.id == id) null widgets) last);
	# Added to its groups, by id.
	extra.station = [
		# Minutes idle before AC 2 turns itself off; 0 is never.
		{ id = "ac2_timeout"; type = "select"; label = "AC 2 auto-off (min idle)";
			value = "eco.experimental.output.ac2.timeout";
			action = "nut.set.eco.experimental.output.ac2.timeout"; param = "value"; }
	];
in
{
	imports = [ inputs.elamon.nixosModules.default ];

	users.users.${user}.linger = true; # the service runs with nobody logged in

	services.nutflow.users.elamon = {
		passwordFile = nutflowPassword;
		allow = allowed;
	};

	# aorus's state, live in the app. elamond shows only its own readings and
	# a NUT source's, but among its own is the state of a systemd unit (of a
	# link, read every 5 s). So what ./dashboard.nix knows about aorus
	# (aorus.yaml, every 10 s and after each button) is kept as three units
	# that do nothing but be active or not, and the tab shows their states.
	# While aorus is down the other two stay as they last were.
	systemd.services = lib.genAttrs (map (m: lib.removeSuffix ".service" m.unit) (lib.attrValues marks)) (unit: {
		description = "A mark for the Elamon app: ${unit}";
		serviceConfig = { Type = "oneshot"; RemainAfterExit = true; ExecStart = "${pkgs.coreutils}/bin/true"; };
		restartIfChanged = false;
		stopIfChanged = false;
	}) // {
		# The NUT user's password: made once, a copy for each side.
		nut-elamon-password = {
			description = "The password of elamond's NUT user";
			wantedBy = [ "multi-user.target" ];
			requiredBy = [ "nutflow.service" ];
			before = [ "nutflow.service" "user@${toString config.users.users.${user}.uid}.service" ];
			path = [ pkgs.coreutils ];
			serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
			script = ''
				umask 077
				mkdir -p /var/lib/secrets
				test -s ${nutflowPassword} || echo "nut-$(head -c 15 /dev/urandom | base32)" > ${nutflowPassword}
				install -d -o ${user} -g ${user} -m 700 ${dirOf elamonPassword}
				install -o ${user} -g ${user} -m 600 ${nutflowPassword} ${elamonPassword}
			'';
		};
		aorus-marks = {
			description = "aorus's state as units, for the Elamon app";
			wantedBy = [ "multi-user.target" ];
			path = [ pkgs.gnused pkgs.systemd ];
			serviceConfig.Type = "oneshot";
			script = ''
				get() { sed -n "s/^  $1: \"\(.*\)\"$/\1/p" ${aorusState}; }
				mark() {
					unit=$1; shift
					if "$@"; then systemctl is-active -q "$unit" || systemctl start "$unit"
					else ! systemctl is-active -q "$unit" || systemctl stop "$unit"; fi
				}
				state=$(get state); source=$(get source)
				mark ${marks.up.unit} [ "$state" = up ]
				[ "$state" = up ] || exit 0
				mark ${marks.hibernate.unit} [ "$(get auto_hibernate)" = on ]
				mark ${marks.battery.unit} [ -n "$source" -a "$source" != - -a "$source" != grid ]
			'';
		};
	};
	systemd.paths.aorus-marks = {
		description = "aorus's state changed";
		wantedBy = [ "multi-user.target" ];
		pathConfig.PathChanged = aorusState;
	};

	services.elamond = {
		enable = true;
		users = [ user ];
		# Built on the phone: its tests (an HTTP server, curl) would only add minutes.
		package = inputs.elamon.packages.${pkgs.stdenv.hostPlatform.system}.elamond.overrideAttrs { doCheck = false; };
		settings = {
			name = "tissot";
			control = true;
			# 5353 is the host's (avahi there); the app has the address from the QR code.
			mdns = false;

			# The chips over graphs and timelines (12 at most). Up to a day they are
			# drawn from 10-second points, up to 30 days from 5-minute ones.
			history.ranges = [ "1h" "6h" "12h" "24h" "2d" "3d" "5d" "7d" "30d" "1y" "all" ];

			# The Keep AC 2 on switch's state, "on" or "off": read while the
			# EcoFlow tab is open, soon after a tap too.
			sources.saver = {
				kind = "command";
				command = [ "${acSaver.keep-ac2}" ];
				format = "text";
				interval = 2;
			};

			sources.eco = {
				kind = "nut";
				ups = "ups";
				capacity_wh = 2048;
				recorder = "/run/upst/upst.sock";
				user = "elamon";
				password_file = elamonPassword;
				commands = split.wrong;
				settings = split.right;
			};

			# Not pages to open (no widget lists them): each is here for its unit's
			# state, link.aorus_<id>.unit_state.
			links = lib.mapAttrs' (id: m: lib.nameValuePair "aorus_${id}" {
				name = m.label; url = "https://dash.${facts.ts_network}"; inherit (m) unit; scope = "system";
			}) marks;

			actions = {
				aorus-wake = {
					name = "Wake aorus"; icon = "bolt"; confirm = false; timeout = 10;
					# AC 1 first, if ./saver.nix cut it in an outage: aorus then powers
					# on by itself, and the packet is for when it only sleeps.
					command = [ "${pkgs.writeShellScript "aorus-wake" ''
						${acSaver.ask-ac1}
						exec ${pkgs.wakeonlan}/bin/wakeonlan ${facts.hosts.aorus.mac}
					''}" ];
				};
				aorus-hold = {
					name = "Keep aorus awake"; icon = "pause"; confirm = false; timeout = 15;
					command = aorus "hold";
				};
				aorus-release = {
					name = "Allow aorus to hibernate"; icon = "play"; confirm = false; timeout = 15;
					command = aorus "release";
				};
				aorus-hibernate = {
					name = "Hibernate aorus now"; icon = "moon"; unlock = true; timeout = 15;
					command = aorus "hibernate";
				};
				ac2-keep = {
					name = "Keep AC 2 on"; icon = "power"; confirm = false; timeout = 5;
					command = [ "${acSaver.keep-ac2}" "{state}" ];
					params.state = { choices = [ "on" "off" ]; labels = { on = "Kept on"; off = "As the saver sees fit"; }; };
				};
				ups-vars = {
					name = "Every variable"; icon = "terminal"; confirm = false; timeout = 10;
					command = [ "${pkgs.nut}/bin/upsc" "ups@localhost" ];
				};
				# For a Bluetooth link that doesn't come back by itself.
				nutflow-restart = {
					name = "Restart nutflow"; icon = "restart"; role = "admin"; timeout = 30;
					command = [ sudo "-n" "/run/current-system/sw/bin/systemctl" "restart" "nutflow.service" ];
				};
			};

			# These and no others: elamond's own (the overview of the computer,
			# processes, sensors and the pages they open) are left out.
			dashboards = lib.mkForce {
				# The chips under the name, on every tab.
				header = {
					title = "Header";
					widgets = [
						{ id = "status"; type = "status"; value = "eco.status"; }
						{ id = "charge"; type = "text"; text = "Battery {eco.battery.charge:percent}"; }
					];
				};

				ecoflow = {
					title = "EcoFlow";
					icon = "battery";
					widgets = arrange (trim (forEco standard.ups.widgets) ++ [
						(volts "battery_amps" "eco.battery.current" "Battery current" "battery")
						(volts "battery_volts" "eco.battery.voltage" "Battery voltage" "battery")
						(volts "volts_in" "eco.input.voltage" "Input voltage" "rx")
						(volts "volts_out" "eco.output.voltage" "Output voltage" "tx")
						{
							id = "nutflow"; type = "group"; label = "nutflow"; icon = "terminal";
							widgets = [
								(button "ups-vars" "Every variable" "terminal")
								(button "nutflow-restart" "Restart nutflow" "restart")
							];
						}
					]);
				};

				aorus = {
					title = "aorus";
					icon = "storage"; # the nearest elamond has to a server
					widgets = [
						(mark "up" marks.up // { span = 4; icon = "storage"; })
						(mark "battery" marks.battery)
						(mark "hibernate" marks.hibernate)
						# AC 1 is aorus and its screens, and nothing else.
						{ id = "draw"; type = "value"; value = "eco.outlet.1.realpower"; label = "Draws (AC 1)"; icon = "bolt"; color = "tx"; spark = true; }
						{ id = "left"; type = "value"; value = "eco.battery.runtime"; label = "EcoFlow lasts"; icon = "battery"; color = "battery"; }
						{
							id = "do"; type = "group"; label = "aorus"; icon = "storage";
							widgets = [
								(button "aorus-wake" "Wake" "bolt")
								(button "aorus-hold" "Keep awake" "pause")
								(button "aorus-release" "Allow hibernate" "play")
								(button "aorus-hibernate" "Hibernate now" "moon" // { span = 4; color = "hot"; })
							];
						}
						{ id = "draw_graph"; type = "graph"; values = [ "eco.outlet.1.realpower" ]; labels = [ "aorus" ];
							colors = [ "tx" ]; label = "Power"; icon = "bolt"; color = "tx"; min = 0; }
					];
				};

				control = {
					title = "Control";
					icon = "control";
					widgets = [
						{
							id = "tissot"; type = "list"; label = "tissot"; icon = "chip";
							items = [
								{ label = "Up"; value = "system.uptime"; }
								{ label = "Load"; text = "{cpu.load1:load}  {cpu.load5:load}  {cpu.load15:load}"; }
								{ label = "Memory"; text = "{mem.used:bytes} of {mem.total:bytes}"; }
								{ label = "System"; value = "system.os"; }
							];
						}
						{ id = "activity"; type = "button"; label = "Activity log"; icon = "clock"; open = "activity"; span = 4; role = "monitor"; }
					];
				};

				inherit (standard) activity;

				# Not a tab: what the app's home-screen widget shows (4 by 2 on
				# the POCO), read every widget_minutes and on a tap. The gauges
				# are rings at the top, the rest lines under them, as many as
				# fit: so what matters most first.
				glance = {
					title = "Glance";
					icon = "battery";
					widgets = [
						{ id = "charge"; type = "gauge"; value = "eco.battery.charge"; label = "Battery"; color = "battery"; }
						# The grid's volts, large in a ring that is full at 250 and
						# empty at 180; none on battery (the station measures nothing).
						{ id = "volts"; type = "gauge"; value = "eco.input.voltage"; label = "Grid"; color = "rx"; min = 180; max = 250; }
						{ id = "load"; type = "gauge"; value = "eco.ups.load"; label = "Load"; color = "tx"; }
						# The outages, as far as a widget tells them (it draws no
						# timeline): on line or on battery, and for how long now.
						{ id = "power"; type = "list"; items = [
							{ label = "Power"; text = "{eco.status} · {eco.status.since:duration}"; }
						]; }
						{ id = "left"; type = "value"; value = "eco.battery.runtime"; label = "Lasts"; }
						(mark "up" marks.up)
						{ id = "grid"; type = "value"; value = "eco.input.realpower"; label = "Grid in"; }
						{ id = "output"; type = "value"; value = "eco.ups.realpower"; label = "Output"; }
					];
				};
			};

			profiles.default.dashboards = [ "ecoflow" "aorus" "control" ];

			# The paired phones, each with a profile of its own. elamond pair
			# writes a phone's table (its name and `use`) to
			# ~/.config/elamon/elamond.d/phones.toml, under the id it prints; what
			# the phone looks like is set here, under the same id.
			profiles.poco-x7-pro = {
				name = "POCO X7 Pro";
				use = "default";
				theme = "dark";
				android.widget = "glance";
				android.widget_minutes = 15; # the least Android allows
			};
		};
	};
}
