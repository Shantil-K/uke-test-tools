#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Keep the battery icon and percentage visible in the Plasma system tray and
# on the lock screen. Run on the tablet as the desktop user.
# usage: ./battery-always.sh status | tray-on | tray-off | lock-on | lock-off
# Needs git for lock-on and lock-off.
# lock-on edits a file of plasma-desktop (sudo); a package update undoes it.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
C=${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc
L=/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreenUi.qml
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}

# prints "PANEL TRAY BATTERY": ids of the panel, its system tray and the battery in it
ids() {
	awk -F'[][]+' '/^\[/ {s=$0; n=split(s,a,/[][]+/)}
		/^plugin=org.kde.plasma.systemtray$/ && n==6 {tray[a[3] " " a[5]]=1}
		/^plugin=org.kde.plasma.battery$/ && n==8 {print a[3], a[5], a[7]; exit}' "$C"
}
panel_stop() { systemctl --user stop plasma-plasmashell.service; }
panel_start() { systemctl --user start plasma-plasmashell.service; }
locked_patch() { grep -q 'id: persistentBattery' "$L"; }

read -r P S B < <(ids) || { echo "no battery found in a system tray" >&2; exit 1; }
G=(--file "$C" --group Containments --group "$P" --group Applets --group "$S")
shown() { kreadconfig6 "${G[@]}" --group General --key shownItems; }
without() { tr ',' '\n' <<< "$1" | grep -vx org.kde.plasma.battery | grep -v '^$' | paste -sd, || true; }

tray() {
	cp -a "$C" "$C.battery-backup"
	local rest; rest=$(without "$(shown)")
	panel_stop
	trap panel_start EXIT
	if [[ $1 == on ]]; then
		kwriteconfig6 "${G[@]}" --group General --key shownItems "${rest:+$rest,}org.kde.plasma.battery"
		kwriteconfig6 "${G[@]}" --group Applets --group "$B" --group Configuration --group General --key showPercentage --type bool true
	else
		kwriteconfig6 "${G[@]}" --group General --key shownItems "$rest"
		kwriteconfig6 "${G[@]}" --group Applets --group "$B" --group Configuration --group General --key showPercentage --type bool false
	fi
}
lock() {
	local rev=(); [[ $1 == off ]] && rev=(-R)
	if [[ $1 == on ]] && locked_patch; then echo "already applied"; return; fi
	if [[ $1 == off ]] && ! locked_patch; then echo "not applied"; return; fi
	cd "$(dirname "$L")"
	git apply "${rev[@]}" --check "$here/lockscreen-battery.patch" ||
		{ echo "$L does not match this patch; nothing changed" >&2; exit 1; }
	sudo git apply "${rev[@]}" "$here/lockscreen-battery.patch"
	sudo restorecon "$L" 2>/dev/null || true
	echo "test with: /usr/libexec/kscreenlocker_greet --testing"
}
case ${1:-} in
tray-on) tray on ;;
tray-off) tray off ;;
lock-on) lock on ;;
lock-off) lock off ;;
status)
	echo "tray: shownItems=$(shown) showPercentage=$(kreadconfig6 "${G[@]}" --group Applets --group "$B" --group Configuration --group General --key showPercentage)"
	locked_patch && echo "lock screen: patched" || echo "lock screen: original" ;;
*) sed -n 3,7p "$0"; exit 2 ;;
esac
