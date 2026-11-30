#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet as root: record scheduler and IRQ events during one
# screen-on, then report how long the touch boot worker waited for a CPU,
# for DMA completions and for timers.
# usage: sudo ./wake-sched.sh     (output /var/tmp/wake-sched.txt)
set -u
here=$(dirname "$(readlink -f "$0")")
T=/sys/kernel/tracing; O=/var/tmp/wake-sched.txt
user=${SUDO_USER:?run with sudo from the desktop user}
EV="sched/sched_switch sched/sched_wakeup irq/irq_handler_entry irq/irq_handler_exit irq/softirq_entry irq/softirq_exit"
echo 0 > $T/tracing_on; echo nop > $T/current_tracer; echo > $T/trace; echo 131072 > $T/buffer_size_kb
for e in $EV; do echo 1 > $T/events/$e/enable; done
P=$(pgrep -u "$user" -x plasmashell | head -1)
E=$(tr '\0' '\n' < /proc/$P/environ | grep -E '^(WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' | tr '\n' ' ')
u() { sudo -u "$user" env $E QT_QPA_PLATFORM=wayland "$@"; }
u kscreen-doctor --dpms off >/dev/null 2>&1; sleep 4
echo 1 > $T/tracing_on; echo "MARK on" > $T/trace_marker
u kscreen-doctor --dpms on >/dev/null 2>&1; sleep 2.5
echo 0 > $T/tracing_on; cat $T/trace > $O
for e in $EV; do echo 0 > $T/events/$e/enable; done
python3 "$here/sched-analyse.py" $O
