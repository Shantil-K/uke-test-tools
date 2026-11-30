#!/system/bin/sh
# Stock HyperOS hardware/driver snapshot for the Xiaomi Pad 7 Linux port.
# Run as root. Output: /data/local/tmp/snap/ (no personal data: no accounts, no app data).
O=/data/local/tmp/snap; rm -rf $O; mkdir -p $O/{power,display,audio,camera,kernel,thermal,cpu,charger-mode,dt,irq,clk}
c() { f=$1; shift; { echo "\$ $*"; "$@"; } > $O/$f 2>&1; }

# --- kernel / modules / boot
c kernel/uname.txt uname -a
c kernel/cmdline.txt cat /proc/cmdline
grep -vE 'serialno|cpuid|vbmeta.digest' /proc/bootconfig > $O/kernel/bootconfig.txt
c kernel/modules.txt cat /proc/modules
c kernel/el-and-cpu-boot.txt sh -c 'dmesg | grep -iE "EL[12]|hyp|gunyah|started at|CPU features|SMP: Total"'
c kernel/dmesg-full.txt dmesg
c kernel/config-hz.txt sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "^CONFIG_(HZ|PREEMPT|SCHED_WALT|ARM64_VA|PM_)" || echo no-config.gz'
c kernel/getprop-hw.txt sh -c 'getprop | grep -iE "ro\.(hardware|board|product\.(device|board|model)|vendor\.build\.fingerprint|boot\.(hwc|hwlevel|hwversion))|bootmode|charger"'

# --- live device tree (blob + selected nodes)
cp /sys/firmware/fdt $O/dt/stock-live.dtb 2>/dev/null
cat /proc/device-tree/model > $O/dt/model.txt 2>/dev/null

# --- power supply / charging (current charger connected)
for p in /sys/class/power_supply/*; do n=$(basename $p); { echo "== $n"; for a in $p/*; do [ -f "$a" ] && [ -r "$a" ] && printf '%s=%s\n' "$(basename $a)" "$(cat $a 2>/dev/null | head -c 300 | tr '\n' ' ')"; done; } > $O/power/psy-$n.txt; done
c power/charger-dmesg.txt sh -c 'dmesg | grep -iE "charg|battery|bms|pd |pd_|usbpd|typec|qc3|qc_|mi_fc|fc2|bq|sc8|ln8|cp_|charge_pump|apdo|pps"'
c power/wakeup-sources.txt cat /sys/kernel/debug/wakeup_sources
c power/mem-sleep.txt sh -c 'cat /sys/power/mem_sleep; cat /sys/power/state; cat /sys/module/printk/parameters/console_suspend 2>/dev/null'
c power/suspend-stats.txt sh -c 'cat /sys/kernel/debug/suspend_stats 2>/dev/null || cat /sys/power/suspend_stats/* 2>/dev/null'

# --- offline charger mode: what HyperOS runs when androidboot.mode=charger
grep -rlsE "on charger|charger_mode|androidboot.mode.*charger" /system/etc/init /vendor/etc/init /odm/etc/init /system_ext/etc/init 2>/dev/null > $O/charger-mode/rc-files.txt
for f in $(cat $O/charger-mode/rc-files.txt); do { echo "### $f"; grep -nE -A12 "on charger|charger" $f; } >> $O/charger-mode/rc-snippets.txt; done
ls -la /system/bin/charger /vendor/bin/*charg* /vendor/bin/hw/*health* 2>/dev/null > $O/charger-mode/binaries.txt
ls -la /vendor/etc/res/images/charger /system/etc/res/images/charger /product/etc/res/images/charger 2>/dev/null >> $O/charger-mode/binaries.txt

# --- display
c display/dsi-panel-dmesg.txt sh -c 'dmesg | grep -iE "mi_disp|dsi_panel|panel|sde_kms|dsi-ctrl|dsi_display" | head -400'
c display/dumpsys-display.txt sh -c 'dumpsys display | grep -iE "mode|refresh|density|hdr|brightness|DisplayDeviceInfo" | head -80'
ls /sys/class/drm/ > $O/display/drm-class.txt 2>&1
for f in /sys/class/backlight/*/*; do [ -f "$f" ] && echo "$f=$(cat $f 2>/dev/null)"; done > $O/display/backlight.txt 2>&1

# --- audio (speaker amps, routing)
c audio/asound-cards.txt sh -c 'cat /proc/asound/cards; cat /proc/asound/pcm'
c audio/amp-dmesg.txt sh -c 'dmesg | grep -iE "fs19|fs1[0-9]|aw88|aw8|tas|cs35|smartpa|speaker|wcd|lpass|audioreach|q6apm|gpr|sound|asoc" | head -400'
c audio/dumpsys-audio.txt sh -c 'dumpsys media.audio_flinger | head -200'
ls -la /vendor/etc/audio* /vendor/etc/*mixer* /odm/etc/*mixer* 2>/dev/null > $O/audio/config-files.txt
for f in $(ls /vendor/etc/mixer_paths*.xml /odm/etc/mixer_paths*.xml /vendor/etc/audio/*/mixer_paths*.xml 2>/dev/null); do cp $f $O/audio/ 2>/dev/null; done
for f in /vendor/etc/fsm_calib* /vendor/firmware/fs19* /odm/etc/fs19* /vendor/etc/*fs19*; do [ -e "$f" ] && ls -la $f; done > $O/audio/amp-files.txt 2>&1
[ -x /vendor/bin/tinymix ] && /vendor/bin/tinymix > $O/audio/tinymix-idle.txt 2>&1

# --- cameras
c camera/camera-dmesg.txt sh -c 'dmesg | grep -iE "cam|sensor|cci|csiphy|eeprom|ov13|ov08|gc0|s5k|imx|actuator|flash" | head -300'
ls /vendor/lib64/camera/ 2>/dev/null > $O/camera/vendor-camera-libs.txt

# --- thermal / cpu / gpu
for z in /sys/class/thermal/thermal_zone*; do echo "$(basename $z) $(cat $z/type) $(cat $z/temp 2>/dev/null)"; done > $O/thermal/zones.txt
for p in /sys/devices/system/cpu/cpufreq/policy*; do echo "== $(basename $p) cpus=$(cat $p/related_cpus) gov=$(cat $p/scaling_governor) min=$(cat $p/cpuinfo_min_freq) max=$(cat $p/cpuinfo_max_freq)"; cat $p/scaling_available_frequencies 2>/dev/null; done > $O/cpu/cpufreq.txt
for f in /sys/class/kgsl/kgsl-3d0/{gpu_model,freq_table_mhz,max_gpuclk,min_clock_mhz,devfreq/available_frequencies,devfreq/governor}; do echo "$(basename $f)=$(cat $f 2>/dev/null)"; done > $O/cpu/gpu.txt
cat /proc/cpuinfo > $O/cpu/cpuinfo.txt

# --- interrupts / clocks / regulators (debugfs if readable)
cat /proc/interrupts > $O/irq/interrupts.txt
cat /sys/kernel/debug/clk/clk_summary > $O/clk/clk_summary.txt 2>/dev/null
cat /sys/kernel/debug/regulator/regulator_summary > $O/clk/regulator_summary.txt 2>/dev/null
cat /sys/kernel/debug/gpio > $O/irq/gpio.txt 2>/dev/null
cat /sys/kernel/debug/pinctrl/*/pinmux-pins > $O/irq/pinmux.txt 2>/dev/null

cd /data/local/tmp && tar czf snap.tgz snap && ls -la snap.tgz
