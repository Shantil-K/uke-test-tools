#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Collect a bug-report bundle on the tablet (Fedora / uke kernel).
# usage: sudo ./collect-logs.sh [OUTPUT_DIR]
# Writes uke-logs-<date>.tar.gz. No passwords or Wi-Fi keys are collected,
# but the journal can contain hostnames and network names: read it before sharing.
set -u
[[ $EUID -eq 0 ]] || { echo "run with sudo" >&2; exit 1; }
out=${1:-/var/tmp}
name=uke-logs-$(date +%Y%m%d-%H%M%S)
d=$out/$name
mkdir -p "$d"
c() { local f=$1; shift; { echo "\$ $*"; "$@"; } > "$d/$f" 2>&1; }

c uname.txt uname -a
c cmdline.txt cat /proc/cmdline
c os-release.txt cat /etc/os-release
c rpm-kernel.txt sh -c 'rpm -qa | grep -iE "kernel|uke|senemos" | sort'
c dmesg.txt dmesg -T
c journal-boot.txt journalctl -b --no-pager -o short-monotonic
c journal-prev-boot.txt journalctl -b -1 --no-pager -o short-monotonic
c failed-units.txt systemctl --failed --no-legend
c boots.txt journalctl --list-boots --no-pager
c pstore.txt sh -c 'ls -la /sys/fs/pstore; for f in /sys/fs/pstore/*; do [ -f "$f" ] && { echo "== $f"; cat "$f"; }; done'

# Display
c drm-connectors.txt sh -c 'for c in /sys/class/drm/card*-*; do echo "$(basename $c) $(cat $c/status 2>/dev/null) $(cat $c/enabled 2>/dev/null)"; sort -u $c/modes 2>/dev/null | tr "\n" " "; echo; done'
c drm-state.txt sh -c 'cat /sys/kernel/debug/dri/*/state 2>/dev/null | head -400'
c dp-debug.txt sh -c 'cat /sys/kernel/debug/dri/*/DP-*/dp_debug 2>/dev/null'
c panel-params.txt sh -c 'grep -H . /sys/module/panel_xiaomi_o82/parameters/* 2>/dev/null'

# Touch
c touch-stats.txt sh -c 'cat /sys/bus/spi/devices/spi1.0/input_stats 2>/dev/null'
[[ -r /sys/bus/spi/devices/spi1.0/wake_drift ]] && cp /sys/bus/spi/devices/spi1.0/wake_drift "$d/touch-wake-drift.bin"

# Storage
c ufs.txt sh -c 'for q in /sys/block/sd*/device/queue_depth; do echo "$q $(cat $q)"; done; dmesg | grep -iE "ufs|OCS error" | tail -40'

# Power and charging
c power-supply.txt sh -c 'for p in /sys/class/power_supply/*; do echo "== $p"; grep -H . $p/* 2>/dev/null | grep -vE "uevent|/power/"; done'
c upower.txt upower -d

# Wi-Fi / Bluetooth
c wifi.txt sh -c 'iw dev; iw list | sed -n "/Supported interface modes/,/Band 1/p;/valid interface combinations/,/^$/p"; nmcli -t -f DEVICE,TYPE,STATE dev'
c wifi-firmware.txt sh -c 'dmesg | grep -iE "ath11k|wpss|remoteproc" | tail -60'
c bluetooth.txt sh -c 'bluetoothctl show 2>&1 | head -20; rfkill list'

# Audio, sensors, input
c audio.txt sh -c 'cat /proc/asound/cards; aplay -l 2>&1'
c iio.txt sh -c 'for i in /sys/bus/iio/devices/iio:device*; do echo "$i $(cat $i/name 2>/dev/null)"; done'
c input.txt sh -c 'cat /proc/bus/input/devices'
c cpu.txt sh -c 'for p in /sys/devices/system/cpu/cpufreq/policy*; do echo "$p $(cat $p/scaling_governor) $(cat $p/scaling_cur_freq)"; done; grep -iE "EL2|hyp" <(dmesg) | head'
c thermal.txt sh -c 'for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type) $(cat $z/temp)"; done'

tar -C "$out" -czf "$out/$name.tar.gz" "$name" && rm -rf "$d"
echo "wrote $out/$name.tar.gz"
