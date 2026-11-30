#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet as the desktop user, inside a logged-in Plasma session.
# N screen-off/on cycles with touchready, plus the NT36532 baseline-reuse
# stats and the per-wake drift map after each wake.
# usage: ./wake-test.sh [CYCLES] [OUTDIR]     (sudo is used for root-only files)
# Note: the time includes starting kscreen-doctor (~200 ms) before KWin commits.
set -u
here=$(dirname "$(readlink -f "$0")")
n=${1:-10}; O=${2:-/var/tmp/wake-test}
S=/sys/bus/spi/devices/spi1.0
[[ -x $here/touchready ]] || cc -O2 -o "$here/touchready" "$here/touchready.c"
P=$(pgrep -u "$(id -un)" -x plasmashell | head -1)
[[ -n $P ]] || { echo "log in to Plasma on the tablet first" >&2; exit 1; }
eval "export $(tr '\0' '\n' < /proc/$P/environ | grep -E '^(WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' | tr '\n' ' ')"
export QT_QPA_PLATFORM=wayland
sudo -v
rm -rf "$O"; mkdir -p "$O"
for i in $(seq 1 "$n"); do
	"$here/touchready" $S/input_stats 1 5 | grep -E 'driver resumed' | tee -a "$O/timing.txt"
	sudo cat $S/input_stats | grep -oE 'baseline_reused=.*' >> "$O/stats.txt"
	[[ -e $S/wake_drift ]] && sudo cat $S/wake_drift > "$O/drift-$i.bin"
done
awk -F'|' '{gsub(/[^0-9+-]/,"",$3); gsub(/[^0-9+-]/,"",$4); r+=$3; f+=$4; k++}
	END {if (k) printf "mean over %d wakes: touch ready %+d ms, first report %+d ms\n", k, r/k, f/k}' "$O/timing.txt"
grep -c 'baseline_reused=1' "$O/stats.txt" | xargs echo "baseline reused in wakes:"
echo "results in $O (analyse drift maps with ./drift-analyse.py $O)"
