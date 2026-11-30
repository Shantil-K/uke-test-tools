#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet: is Wi-Fi Direct (needed for Miracast) usable?
# Checks the driver's interface modes, the P2P device in NetworkManager,
# wpa_supplicant errors, WPSS firmware crashes and the MAC address list.
set -u
echo "== interface modes"; iw list | sed -n '/Supported interface modes/,/Band 1/p' | grep '\*'
echo "== combinations";    iw list | grep -A2 'valid interface combinations' | tail -2
echo "== wiphy addresses"; cat /sys/class/ieee80211/phy*/addresses 2>/dev/null
echo "== interfaces";      iw dev | grep -E 'Interface|addr|type'
echo "== NetworkManager";  nmcli -t -f DEVICE,TYPE,STATE dev | grep -vE '^lo:'
echo "== wpa_supplicant P2P errors (this boot)"
journalctl -b -u wpa_supplicant --no-pager 2>/dev/null | grep -iE 'p2p.*(fail|could not)' | tail -5
echo "== Wi-Fi firmware crashes (this boot): $(dmesg 2>/dev/null | grep -c 'crash detected in wpss')"
dmesg 2>/dev/null | grep -E 'Asserted in' | tail -3
