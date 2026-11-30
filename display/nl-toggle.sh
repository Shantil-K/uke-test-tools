#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet inside the Plasma session: toggle Night Light N times and
# count panel power-ups (unwanted modesets) and KWin EBUSY commit failures.
# usage: ./nl-toggle.sh LABEL N
set -u
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus XDG_RUNTIME_DIR=/run/user/$(id -u)
q=$(command -v qdbus6 || command -v qdbus || echo /usr/lib64/qt6/bin/qdbus)
fll() { journalctl -b -k --no-pager | grep -c "FLL cold-start"; }
ebusy() { journalctl -b --no-pager | grep -c "Atomic commit failed: EBUSY"; }
kwriteconfig6 --file kwinrc --group NightColor --key Mode Constant
kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature 3400
f0=$(fll) e0=$(ebusy)
for i in $(seq 1 "$2"); do
	kwriteconfig6 --file kwinrc --group NightColor --key Active true;  $q org.kde.KWin /KWin reconfigure >/dev/null; sleep 4
	kwriteconfig6 --file kwinrc --group NightColor --key Active false; $q org.kde.KWin /KWin reconfigure >/dev/null; sleep 4
done
echo "$1: toggles=$2 panel_powerups=$(( $(fll) - f0 )) ebusy=$(( $(ebusy) - e0 ))"
