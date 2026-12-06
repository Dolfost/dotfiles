#!/bin/sh
# Saves the tail of the running gpu-screen-recorder replay buffer (bin/gscope
# starts one per game) and says so, or says that no buffer is running - a
# silent key would be mistaken for a saved clip.
#
# Usage: replay_save.sh <10s|30s|1m|5m|10m|30m>

case $1 in
	10s) n=1; label='10 seconds' ;;
	30s) n=2; label='30 seconds' ;;
	1m)  n=3; label='minute'     ;;
	5m)  n=4; label='5 minutes'  ;;
	10m) n=5; label='10 minutes' ;;
	30m) n=6; label='30 minutes' ;;
	*)   sed -n '2,6p' "$0"; exit 1 ;;
esac

# Replay instances only (-r): a plain recording has no handler for these
# signals and would be killed by one. Anchored to the binary so a shell that
# merely carries such a command line in its arguments is not hit either.
if pkill "-RTMIN+$n" -f '^[^ ]*/gpu-screen-recorder -w .* -r [0-9]'; then
	notify-send -u low -a replay "󰑊  Clip saved" "The last $label"
else
	notify-send -u low -a replay "󰑊  No clip" "No replay buffer is running"
fi
