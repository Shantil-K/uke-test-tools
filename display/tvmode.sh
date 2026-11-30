#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet: switch the external output to KWin mode N with a full
# output off/on (a live mode switch can leave some hubs on "no signal"),
# then print what the kernel drives. Needs sudo for debugfs.
# usage: ./tvmode.sh N [CONNECTOR]   (list modes with ./ks.sh -o)
set -u
here=$(dirname "$(readlink -f "$0")")
n=$1; con=${2:-DP-1}
"$here/ks.sh" output.$con.disable >/dev/null; sleep 2
"$here/ks.sh" output.$con.enable output.$con.mode.$n >/dev/null; sleep 3
echo "kwin: $("$here/ks.sh" -o | grep -oE '[0-9]+:[0-9x@.]+\*' | head -1)"
sudo bash -c "grep -hE 'mode:|lm\[' /sys/kernel/debug/dri/*/state | head -6
grep -hE 'active =|refresh|pixel clock|bpp|bw_code|num_lanes' /sys/kernel/debug/dri/*/$con/dp_debug 2>/dev/null | sort -u | tr -s '\t ' ' ' | tr '\n' ';'; echo"
