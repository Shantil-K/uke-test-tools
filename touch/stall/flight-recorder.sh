#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Touch flight recorder: logs frames in which 6 spread nodes moved together, or
# whose usually constant header fields changed, charger commands and touch
# boots. Root. The kprobe offsets match struct nvt_uke_matrix of COPR build
# 11407837 (patches 01-11) only; check them for any other driver.
# It replaces all kprobe events of the main trace instance.
TR=/sys/kernel/tracing; cd $TR; O=${1:-/var/tmp/flight2}; mkdir -p $O
arm(){ echo 0 > tracing_on; echo 0 > events/kprobes/enable 2>/dev/null; echo > trace; echo > kprobe_events; echo mono > trace_clock; echo 4096 > buffer_size_kb; echo 0 > options/overwrite
H='q=+24404(%x0):u32 s=+24400(%x0):u32 ctr=+0(%x1):u16 mode=+2(%x1):u8 h8=-56(+8(%x1)):x32 h20=-44(+8(%x1)):x32 h24=-40(+8(%x1)):x32 h32=-32(+8(%x1)):x32 h44=-20(+8(%x1)):x32 h48=-16(+8(%x1)):x16 h52=-12(+8(%x1)):x32 h56=-8(+8(%x1)):x32'
N='a=+12200(%x0):s32 b=+13400(%x0):s32 c=+14600(%x0):s32 d=+15800(%x0):s32 e=+17000(%x0):s32 f=+18200(%x0):s32 ma=+1300(+8(%x1)):s16 md=+3100(+8(%x1)):s16 ra=+2600(%x0):s32 rd=+6200(%x0):s32'
echo "p:sh nvt_uke_matrix_process $H $N" >> kprobe_events; echo "p:hd nvt_uke_matrix_process $H ma=+1300(+8(%x1)):s16" >> kprobe_events
echo "p:chg nvt_uke_charger c=%x1:u32" >> kprobe_events; echo "p:bootw nvt_boot_worker" >> kprobe_events
echo '(s == 32) && ((a > 25 && b > 25 && c > 25 && d > 25 && e > 25 && f > 25) || (a < -15 && b < -15 && c < -15 && d < -15 && e < -15 && f < -15))' > events/kprobes/sh/filter
echo 'mode != 4 || h8 != 0x4bf || h20 != 0xf00 || h24 != 0x560604 || h44 != 0x14381310 || h48 != 0x283c || h52 != 0x3000090 || h56 != 0x1000003' > events/kprobes/hd/filter
for e in sh hd chg bootw; do echo 1 > events/kprobes/$e/enable; done; echo 1 > tracing_on; }
arm; echo "# uptime time online temp cap brightness usbtype packets active" > $O/st; n=0
while [ $SECONDS -lt 28800 ]; do
 echo "$(awk '{print $1}' /proc/uptime) $(date +%T) $(cat /sys/class/power_supply/qcom-battmgr-usb/online) $(cat /sys/class/power_supply/qcom-battmgr-bat/temp) $(cat /sys/class/power_supply/qcom-battmgr-bat/capacity) $(cat /sys/class/backlight/*/brightness | head -1) $(grep -oE 'packets=[0-9]+|active=\S+' /sys/bus/spi/devices/spi1.0/input_stats | tr '\n' ' ')" >> $O/st
 if [ "$(grep -c ' sh: ' trace)" -gt 300 ]; then n=$((n+1)); cat trace > $O/shift-$n-$(date +%H%M%S); chmod -R a+rX $O; [ $n -ge 8 ] && break; arm; sleep 20; fi; sleep 3
done
