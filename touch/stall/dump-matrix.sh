#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Dumps the NT36532 matrix state (quiet, samples, all deltas and references)
# for 0.25 s. Root; argument: output prefix. Same offset warning as
# flight-recorder.sh, and it stops a running flight recorder.
set -u; O=$1; TR=/sys/kernel/tracing; cd $TR
echo nop > current_tracer; echo > trace; echo 0 > events/kprobes/enable 2>/dev/null; echo > kprobe_events; echo mono > trace_clock; echo 8192 > buffer_size_kb
f=nvt_uke_matrix_process
echo "p:nvq $f q=+24404(%x0):u32 s=+24400(%x0):u32" >> kprobe_events || exit 1
for arr in d:9600 r:0; do n=${arr%%:*}; base=${arr##*:}; for e in 0 1 2 3; do a=""; for k in $(seq 0 9); do i=$((e*640+k*64)); [ $i -ge 2400 ] && continue; c=$((2400-i)); [ $c -gt 64 ] && c=64; a="$a v$k=+$((base+i*4))(%x0):s32[$c]"; done; echo "p:nv${n}$e $f $a" >> kprobe_events || echo "fail $n$e"; done; done
echo 1 > events/kprobes/nvq/enable; for n in d r; do for e in 0 1 2 3; do echo 1 > events/kprobes/nv$n$e/enable; done; done
echo 1 > tracing_on; sleep 0.25; echo 0 > tracing_on; cat trace > $O.trace
echo 0 > events/kprobes/enable; echo > kprobe_events; echo > trace; echo 1408 > buffer_size_kb; chmod 644 $O.trace; grep -c nvq: $O.trace
