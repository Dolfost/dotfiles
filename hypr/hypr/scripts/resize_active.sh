#!/bin/sh
# SUPER + R: ask for a size and give it to the active window (a floating one;
# a tiled window takes what its layout allows). "800 600" is pixels, "50% 40%"
# is a share of the window's monitor; the two can be mixed.

win=$(hyprctl activewindow -j) || exit 1
addr=$(printf '%s' "$win" | jq -r '.address // empty')
[ -n "$addr" ] || exit 0

# shellcheck disable=SC2046 # split into width and height
set -- $(walker --dmenu --inputonly --placeholder "Resize window: width height or width% height%")
[ $# -eq 2 ] || exit 0

# The monitor's size as windows see it: scaled, and turned if it is rotated
mon=$(hyprctl monitors -j | jq -r --argjson id "$(printf '%s' "$win" | jq .monitor)" '
	.[] | select(.id == $id) | . as $m
	| [.width / .scale, .height / .scale] | map(floor)
	| if $m.transform % 2 == 1 then reverse else . end | join(" ")')

px() { # <size> <the monitor's side>
	case $1 in
		*%) n=${1%\%}; case $n in ''|*[!0-9]*) return 1 ;; esac; echo $(( $2 * n / 100 )) ;;
		''|*[!0-9]*) return 1 ;;
		*) echo "$1" ;;
	esac
}
w=$(px "$1" "${mon% *}") && h=$(px "$2" "${mon#* }") && [ "$w" -gt 0 ] && [ "$h" -gt 0 ] || {
	notify-send -u low -t 3000 'Resize window' "Not a size: $*"
	exit 1
}

# The Lua dispatcher (hypr/hyprland.lua); it takes pixels only
hyprctl dispatch "hl.dsp.window.resize({ x = $w, y = $h, exact = true, window = 'address:$addr' })" >/dev/null
