#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# PC side (Linux Mint / Ubuntu, X11): share this PC's keyboard and mouse with
# the tablet. Barrier speaks the protocol the tablet's Deskflow client uses.
#
#   ./barrier-server-setup.sh install [right|left]   install, configure, start
#   ./barrier-server-setup.sh trust-client SHA256    accept the tablet's certificate
#   ./barrier-server-setup.sh fingerprint            print this server's SHA256
#
# TABLET_NAME (default uke) must match the tablet's Deskflow screen name.
set -euo pipefail
TABLET_NAME=${TABLET_NAME:-uke}
SSL=$HOME/.local/share/barrier/SSL
CONF=$HOME/.config/barrier/barrier.conf
UNIT=$HOME/.config/systemd/user/barriers.service

fingerprint() {
	openssl x509 -in "$SSL/Barrier.pem" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d : | tr A-F a-f
}

case ${1:-} in
install)
	side=${2:-right}; [[ $side == right || $side == left ]] || { echo "side: right or left" >&2; exit 1; }
	other=$([[ $side == right ]] && echo left || echo right)
	command -v barriers >/dev/null || { command -v pkexec >/dev/null && pkexec apt-get install -y barrier || sudo apt-get install -y barrier; }
	mkdir -p "$SSL/Fingerprints" "$(dirname "$CONF")" "$(dirname "$UNIT")"
	if [[ ! -f $SSL/Barrier.pem ]]; then
		(umask 077; openssl req -x509 -nodes -days 3650 -newkey rsa:2048 -subj /CN=Barrier \
			-keyout "$SSL/Barrier.pem" -out "$SSL/Barrier.pem" 2>/dev/null)
	fi
	me=$(hostname)
	cat > "$CONF" <<EOF
section: screens
	$me:
	$TABLET_NAME:
end
section: links
	$me:
		$side = $TABLET_NAME
	$TABLET_NAME:
		$other = $me
end
section: options
	clipboardSharing = true
	switchDelay = 0
end
EOF
	cat > "$UNIT" <<EOF
[Unit]
Description=Barrier server (keyboard/mouse sharing with the tablet)
After=graphical-session.target
PartOf=graphical-session.target

[Service]
ExecStart=/usr/bin/barriers --no-daemon --no-restart --no-tray --name $me --address 0.0.0.0:24800 --config $CONF --debug INFO
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
EOF
	systemctl --user daemon-reload
	systemctl --user enable --now barriers.service
	command -v ufw >/dev/null && sudo -n ufw status 2>/dev/null | grep -q "Status: active" &&
		echo "ufw is active: allow the port with  sudo ufw allow 24800/tcp"
	echo "server running; tablet is to the $side of $me"
	echo "server SHA256 (give to the tablet setup):  $(fingerprint)"
	;;
trust-client)
	fp=$(tr -d ': ' <<<"${2:?SHA256 of the tablet certificate}" | tr A-F a-f)
	[[ $fp =~ ^[0-9a-f]{64}$ ]] || { echo "expected a SHA256 fingerprint" >&2; exit 1; }
	mkdir -p "$SSL/Fingerprints"
	grep -qx "v2:sha256:$fp" "$SSL/Fingerprints/TrustedClients.txt" 2>/dev/null ||
		echo "v2:sha256:$fp" >> "$SSL/Fingerprints/TrustedClients.txt"
	echo "trusted client $fp"
	;;
fingerprint) fingerprint ;;
*) sed -n '3,10p' "$0"; exit 1 ;;
esac
