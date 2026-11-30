#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet as root. function_graph trace of screen-on cycles.
# usage: sudo ./wake-trace.sh CYCLES DEPTH FUNC...   (output /var/tmp/wake-trace.txt)
# examples:
#   sudo ./wake-trace.sh 2 2 msm_atomic_commit_tail o82_prepare o82_first_frame nvt_boot_worker
#   sudo ./wake-trace.sh 2 3 nvt_uke_boot nvt_uke_coordinate_mode
#   sudo ./wake-trace.sh 2 4 drm_atomic_bridge_chain_pre_enable
# Deep traces add overhead; compare timings only at the same depth.
set -u
n=$1; depth=$2; shift 2
T=/sys/kernel/tracing; O=/var/tmp/wake-trace.txt
user=${SUDO_USER:?run with sudo from the desktop user}
echo 0 > $T/tracing_on; echo nop > $T/current_tracer; echo > $T/trace
echo 65536 > $T/buffer_size_kb
echo function_graph > $T/current_tracer
echo 1 > $T/options/funcgraph-abstime; echo 1 > $T/options/funcgraph-proc
echo "$depth" > $T/max_graph_depth
: > $T/set_graph_function
for f in "$@"; do echo "$f" >> $T/set_graph_function 2>/dev/null || echo "not traceable: $f" >&2; done
P=$(pgrep -u "$user" -x plasmashell | head -1)
E=$(tr '\0' '\n' < /proc/$P/environ | grep -E '^(WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' | tr '\n' ' ')
u() { sudo -u "$user" env $E QT_QPA_PLATFORM=wayland "$@"; }
: > $O
for i in $(seq 1 "$n"); do
	u kscreen-doctor --dpms off >/dev/null 2>&1; sleep 4
	echo > $T/trace; echo 1 > $T/tracing_on
	echo "MARK on" > $T/trace_marker
	u kscreen-doctor --dpms on >/dev/null 2>&1; sleep 3
	echo 0 > $T/tracing_on
	echo "##### cycle $i" >> $O; cat $T/trace >> $O
done
echo nop > $T/current_tracer; : > $T/set_graph_function
echo "wrote $O"
