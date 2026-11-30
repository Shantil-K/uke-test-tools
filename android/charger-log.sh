#!/system/bin/sh
O=/data/local/tmp/chg; rm -rf $O; mkdir -p $O
dump() { for p in /sys/class/power_supply/* /sys/class/qcom-battery; do [ -d $p ] || continue; echo "== $p"; for a in $p/*; do [ -f "$a" ] && [ -r "$a" ] && printf '%s=%s\n' "$(basename $a)" "$(cat $a 2>/dev/null | head -c 200 | tr '\n' ' ')"; done; done; }
dump > $O/props-t0.txt
i=0; while [ $i -lt 30 ]; do
  echo "$(cut -d' ' -f1 /proc/uptime) usb_type=$(cat /sys/class/power_supply/usb/usb_type 2>/dev/null | grep -oE '\[[A-Z_a-z0-9]+\]') in_V=$(cat /sys/class/power_supply/usb/voltage_now) in_I=$(cat /sys/class/power_supply/usb/current_now 2>/dev/null) icl=$(cat /sys/class/power_supply/usb/input_current_limit) bat_I=$(cat /sys/class/power_supply/battery/current_now) bat_V=$(cat /sys/class/power_supply/battery/voltage_now) qc=$(cat /sys/class/qcom-battery/quick_charge_type 2>/dev/null) pd_verifed=$(cat /sys/class/qcom-battery/pd_verifed 2>/dev/null) apdo=$(cat /sys/class/qcom-battery/apdo_max 2>/dev/null) cap=$(cat /sys/class/power_supply/battery/capacity) temp=$(cat /sys/class/power_supply/battery/temp)" >> $O/timeline.txt
  sleep 2; i=$((i+1))
done
dump > $O/props-t60.txt
dmesg | grep -iE "charg|pd |pd_|usbpd|typec|ucsi|qc|fc2|mi_|apdo|pps|battery|bms|cp_|pump|ln8|sc8|bq2|xm_" > $O/dmesg-charger.txt
logcat -d | grep -iE "charg|batterysecret|health|pd_|quick|fc2|mi_charge" | tail -300 > $O/logcat-charger.txt
cd /data/local/tmp && tar czf chg.tgz chg && echo done
