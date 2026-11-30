#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Raw 64-byte frame headers and the level of 16 nodes. Root.
# usage: frame-headers.sh SECONDS OUTFILE. Same warnings as dump-matrix.sh.
TR=/sys/kernel/tracing; cd $TR; echo 0 > tracing_on; echo 0 > events/kprobes/enable 2>/dev/null; echo > trace; echo > kprobe_events; echo mono > trace_clock; echo 1 > options/overwrite; echo 16384 > buffer_size_kb
echo 'p:lv nvt_uke_matrix_process q=+24404(%x0):u32 s=+24400(%x0):u32 ctr=+0(%x1):u16 mode=+2(%x1):u8 h=-64(+8(%x1)):x8[64] m=+1200(+8(%x1)):s16[16] r=+2400(%x0):s32[16]' >> kprobe_events || { dmesg | tail -2; exit 1; }
echo 1 > events/kprobes/lv/enable; echo 1 > tracing_on; sleep $1; echo 0 > tracing_on; cat trace > $2; chmod 644 $2; echo 0 > events/kprobes/enable; echo > kprobe_events; echo > trace; echo 1408 > buffer_size_kb; grep -c lv: $2
