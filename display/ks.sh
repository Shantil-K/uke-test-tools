#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run kscreen-doctor inside the logged-in Plasma session (works over SSH).
# usage: ./ks.sh -o | ./ks.sh output.DP-1.mode.1 | ./ks.sh --dpms off
P=$(pgrep -u "$(id -un)" -x plasmashell | head -1)
[[ -n $P ]] || { echo "no Plasma session for $(id -un); log in on the tablet first" >&2; exit 1; }
eval "export $(tr '\0' '\n' < /proc/$P/environ | grep -E '^(WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=' | tr '\n' ' ')"
kscreen-doctor "$@" 2>&1 | sed 's/\x1b\[[0-9;]*m//g'
