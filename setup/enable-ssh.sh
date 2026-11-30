#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet (Fedora) to allow SSH logins from the PC used for testing.
#   sudo systemctl enable --now sshd
set -euo pipefail

sudo systemctl enable --now sshd
systemctl is-active --quiet sshd && echo "sshd is running"

# Show where to connect.
ip -4 -o addr show scope global | awk '{print "address: " $4 " on " $2}'
echo "connect with: ssh $(id -un)@<address>"
