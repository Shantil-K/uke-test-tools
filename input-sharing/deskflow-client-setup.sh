#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Tablet side (Fedora KDE, Wayland): use the PC's keyboard and mouse through
# Deskflow in client mode. Run as the desktop user, not root.
#
#   ./deskflow-client-setup.sh install SERVER_IP SERVER_SHA256
#       installs Deskflow, writes its settings and TLS certificate, trusts the
#       server certificate and starts the client as a user service
#   ./deskflow-client-setup.sh fingerprint     print this client's SHA256
#
# The first time, Plasma asks to allow remote input control: choose Allow.
set -euo pipefail
NAME=${NAME:-$(hostname -s)}
DIR=$HOME/.config/Deskflow
TLS=$DIR/tls
UNIT=$HOME/.config/systemd/user/deskflow-client.service

fingerprint() {
	openssl x509 -in "$TLS/deskflow.pem" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d : | tr A-F a-f
}

case ${1:-} in
install)
	server=${2:?server IP}
	fp=$(tr -d ': ' <<<"${3:?server SHA256 from barrier-server-setup.sh}" | tr A-F a-f)
	[[ $fp =~ ^[0-9a-f]{64}$ ]] || { echo "expected a SHA256 fingerprint" >&2; exit 1; }
	rpm -q deskflow openssl >/dev/null 2>&1 || sudo dnf -y install deskflow openssl
	mkdir -p "$TLS" "$(dirname "$UNIT")"
	cat > "$DIR/Deskflow.conf" <<EOF
[core]
screenName=$NAME
computerName=$NAME
port=24800
[client]
remoteHost=$server
[security]
tlsEnabled=true
checkPeerFingerprints=true
[log]
level=INFO
EOF
	if [[ ! -f $TLS/deskflow.pem ]]; then
		(umask 077; openssl req -x509 -nodes -days 3650 -newkey rsa:2048 -subj /CN=Deskflow \
			-keyout "$TLS/deskflow.pem" -out "$TLS/deskflow.pem" 2>/dev/null)
	fi
	grep -qx "v2:sha256:$fp" "$TLS/trusted-servers" 2>/dev/null || echo "v2:sha256:$fp" >> "$TLS/trusted-servers"
	cat > "$UNIT" <<EOF
[Unit]
Description=Deskflow client (keyboard/mouse from the PC)
After=graphical-session.target
PartOf=graphical-session.target

[Service]
ExecStart=/usr/bin/deskflow-core client -s $DIR/Deskflow.conf
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
EOF
	systemctl --user daemon-reload
	systemctl --user enable --now deskflow-client.service
	echo "client started as '$NAME' -> $server:24800"
	echo "client SHA256 (run on the PC):  ./barrier-server-setup.sh trust-client $(fingerprint)"
	;;
fingerprint) fingerprint ;;
*) sed -n '3,12p' "$0"; exit 1 ;;
esac
