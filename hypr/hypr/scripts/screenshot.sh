#!/bin/sh
# hyprshot wrapper: silences its generic notification and sends one that
# names the capture type (Screen / Window / Region) with an image preview and
# an Annotate button, which opens the shot in satty.
#
# Usage: screenshot.sh <output|window|region> [dir]
#        screenshot.sh ocr
#   output | window | region  save to dir (default ~/Pictures/Screenshots)
#                             and copy the image to the clipboard
#   ocr                       select a region and copy the text in it
#                             (English and Ukrainian); nothing is saved

mode=$1
dir=${2:-$HOME/Pictures/Screenshots}

ocr() {
	if ! command -v tesseract >/dev/null; then
		notify-send -u low -a screenshot '󰊄  Text capture' 'tesseract is not installed'
		exit 1
	fi
	# no geometry means the selection was cancelled: stay quiet
	area=$(slurp 2>/dev/null) || exit 0
	# Screen text is small for tesseract, which is trained on print: doubled,
	# it reads noticeably better. --psm 6 takes the region as one block of
	# text and skips the layout analysis, which loses short lines.
	text=$(grim -g "$area" - | magick png:- -resize 200% png:- |
		tesseract stdin stdout -l eng+ukr --psm 6 2>/dev/null |
		sed -e 's/[[:space:]]*$//' -e '/./,$!d')
	if [ -z "$text" ]; then
		notify-send -u low -a screenshot '󰊄  Text capture' 'No text found'
		exit 0
	fi
	printf '%s' "$text" | wl-copy
	notify-send -u low -a screenshot '󰊄  Text copied to clipboard' \
		"$(printf '%s' "$text" | head -n 3 | cut -c 1-80)"
}

case $mode in
	output) label='Screen'; extra='-m active' ;;
	window) label='Window'; extra='-m active' ;;
	region) label='Region'; extra=''          ;;
	ocr)    ocr; exit                         ;;
	*)      sed -n '2,11p' "$0"; exit 1       ;;
esac

file="$label $(date '+%Y-%m-%d at %H.%M.%S').png"
hyprshot -s -m "$mode" $extra -o "$dir" -f "$file"
# no file means the selection was cancelled: stay quiet
[ -f "$dir/$file" ] || exit 0

if ! command -v satty >/dev/null; then
	notify-send -u low -a screenshot -i "$dir/$file" \
		"󰹑  $label screenshot" "Saved and copied to clipboard"
	exit 0
fi

# With an action notify-send waits for the click, so this part runs in the
# background and the bind returns at once. -t: the three seconds a low
# notification gets (timeout-low in swaync) are too few to reach the button.
# notify-send stops waiting at the same moment, so nothing is left running,
# and the button on the copy kept in the notification center does nothing
# after that.
#
# satty: Enter or the copy button copies the result and saves it next to the
# original, which stays as it was. --resize smart: without it the
# window is the size of the shot, a whole screen for a whole screen, which
# as a float (rules.lua satty-float) covers everything.
{
	action=$(notify-send -u low -t 8000 -a screenshot -i "$dir/$file" \
		-A annotate=Annotate \
		"󰹑  $label screenshot" "Saved and copied to clipboard")
	[ "$action" = annotate ] || exit 0
	exec satty --resize smart --filename "$dir/$file" \
		--output-filename "$dir/${file%.png} annotated.png" \
		--copy-command wl-copy \
		--actions-on-enter save-to-clipboard,save-to-file,exit \
		--actions-on-right-click save-to-clipboard,save-to-file
} >/dev/null 2>&1 &
