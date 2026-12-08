#!/bin/sh
# Brightness of the focused monitor: the internal panel through brightnessctl,
# an external one over DDC (ddcutil). Nothing happens on a monitor that has
# neither.
#
# DDC is slow, so two things are kept in XDG_RUNTIME_DIR (gone at logout):
# - which i2c bus each connector is on; `ddcutil detect` runs again by itself
#   when the focused connector is not in the list (a monitor plugged in since)
#   or was found without DDC more than a minute ago;
# - the level each external monitor was last set to, so a keypress does not
#   read it back first. It is trusted for a minute and then read from the
#   monitor again, as its own buttons or the outage profile
#   (nix/modules/user/power) may have changed it meanwhile.
# The OSD shows the new level at once and the monitor follows: a held key
# queues its writes behind one lock per monitor, and each takes the newest
# level, so the ones made stale while waiting are skipped.
#
# Usage: brightness.sh <command> [monitor, e.g. HDMI-A-1, instead of the focused one]
#   max | min                 set brightness to maximum / minimum
#   small-inc | small-dec     +-1%
#   inc | dec                 +-5%
#   large-inc | large-dec     +-10%
#   refresh                   forget the detected monitors and their levels

small_step=1
step=5
large_step=10

run=${XDG_RUNTIME_DIR:-/tmp}
cache=$run/ddc-buses # "<connector> <i2c bus, or - for none>" per line
ddc_cmd='ddcutil --noverify --sleep-multiplier .1'

detect_buses() {
	# "Invalid display" sections are eDP panels and other outputs without DDC
	ddcutil detect -t 2>/dev/null | awk '
		/^Display /{ok=1} /^Invalid display/{ok=0}
		/I2C bus:/{bus=$0; sub(".*\\/dev\\/i2c-", "", bus)}
		/DRM connector:/{c=$NF; sub("^card[0-9]+-", "", c); print c, (ok ? bus : "-")}' > "$cache.new"
	mv "$cache.new" "$cache"
}

bus_of() { awk -v c="$1" '$1 == c { print $2; exit }' "$cache" 2>/dev/null; }

case $1 in
	max)       set=100              ;;
	min)       set=0                ;;
	small-inc) add=$small_step      ;;
	small-dec) add=-$small_step     ;;
	inc)       add=$step            ;;
	dec)       add=-$step           ;;
	large-inc) add=$large_step      ;;
	large-dec) add=-$large_step     ;;
	refresh)   rm -f "$cache" "$run"/brightness-ddc-*; detect_buses; exit ;;
	*)         sed -n '2,22p' "$0"; exit 1 ;;
esac

mon=${2:-$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name')}
[ -n "$mon" ] || exit 1

value= # resulting percent, shown as the OSD / notification progress bar

case $mon in
eDP*|LVDS*|DSI*)
	command -v brightnessctl >/dev/null || exit 0
	case ${set:-$add} in
		-*) arg=${add#-}%- ;;
		*)  arg=${set:-$add}%${add:++} ;;
	esac
	value=$(brightnessctl -m set "$arg" | cut -d, -f4 | tr -d %)
	;;
*)
	command -v ddcutil >/dev/null || exit 0
	bus=$(bus_of "$mon")
	# Detect when the connector is new, and again when it had no DDC the last
	# time and that was over a minute ago: a monitor that was asleep or just
	# plugged in answers later. One detection at a time; the presses queued
	# behind it find its result.
	stale() { [ -z "$bus" ] || { [ "$bus" = - ] && [ -z "$(find "$cache" -mmin -1 2>/dev/null)" ]; }; }
	if stale; then
		exec 6>>"$cache.lock"
		flock 6
		bus=$(bus_of "$mon")
		if stale; then
			detect_buses
			bus=$(bus_of "$mon")
			# unknown to ddcutil: remember that, detection takes a while
			[ -n "$bus" ] || { echo "$mon -" >> "$cache"; bus=-; }
		fi
		exec 6>&-
	fi
	[ "$bus" != - ] || exit 0

	# "<percent> <the monitor's raw maximum>"
	level=$run/brightness-ddc-$bus
	exec 8>>"$level.lock"
	flock 8
	if [ -n "$(find "$level" -mmin -1 2>/dev/null)" ]; then
		read -r value max < "$level"
	else
		# "VCP 10 C <current> <maximum>"
		# shellcheck disable=SC2046 # split into fields
		set -- $($ddc_cmd --bus "$bus" getvcp 0x10 -t 2>/dev/null)
		[ -n "$5" ] && [ "$5" -gt 0 ] || exit 0
		max=$5
		value=$(( ($4 * 100 + max / 2) / max ))
		echo "$value" > "$level.sent" # what the monitor has, whoever set it
	fi
	value=$(( ${set:-value + add} ))
	[ "$value" -gt 100 ] && value=100
	[ "$value" -lt 0 ] && value=0
	echo "$value $max" > "$level"
	flock -u 8

	# The write, behind the OSD. One at a time per monitor; whoever gets the
	# lock sends the newest level unless the one before it already did.
	(
		flock 7
		read -r want max < "$level"
		[ "$want" = "$(cat "$level.sent" 2>/dev/null)" ] && exit
		$ddc_cmd --bus "$bus" setvcp 0x10 $(( (want * max + 50) / 100 )) 2>/dev/null &&
			echo "$want" > "$level.sent"
	) 7>>"$level.write" 8>&- &
	;;
esac

[ -n "$value" ] || exit 0

# A held-down key runs several of these at once. From here on they go one at
# a time: swayosd-client sends the icon, the bar and the text as separate
# messages, and those of concurrent clients interleave into an OSD with parts
# missing or piled up; the notification below has its own race, described
# there.
id_file=$run/brightness-notify-id
exec 9>>"$id_file"
flock 9

# swayosd draws the level as an OSD, the same one the volume keys get, on the
# monitor being changed. Its client fails when the server is not running, and
# the notification below takes over, as it does where swayosd is not
# installed.
if command -v swayosd-client >/dev/null &&
	swayosd-client --monitor "$mon" --custom-icon display-brightness-symbolic \
		--custom-progress "$(awk -v v="$value" 'BEGIN { printf "%.2f", v / 100 }')" \
		--custom-progress-text "$value%" 2>/dev/null; then
	exit 0
fi

# -e (transient) keeps every repeat out of the notification-center history.
# swaync only replaces notifications by IDs it assigned itself, so a fixed -r
# value stacks a new popup per keypress: persist the ID that -p prints and feed
# it back on the next run instead. The lock above keeps concurrent runs from
# racing past the file and each spawning their own popup.
id=$(cat "$id_file")
notify-send -p -e -u low -t 1500 -a brightness -h int:value:"$value" \
	${id:+-r "$id"} '󰃝  Brightness' > "$id_file"
