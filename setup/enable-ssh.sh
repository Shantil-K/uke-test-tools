#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run on the tablet (Fedora) to allow SSH logins from the PC used for testing.
#   sudo systemctl enable --now sshd
#   sudo dnf install kitty-terminfo
set -euo pipefail

sudo systemctl enable --now sshd
systemctl is-active --quiet sshd && echo "sshd is running"

# Lets the shell draw correctly in a kitty terminal over SSH (TERM=xterm-kitty).
# Without it, typing past the end of the line garbles the display.
sudo dnf install -y kitty-terminfo

# Show where to connect.
ip -4 -o addr show scope global | awk '{print "address: " $4 " on " $2}'
echo "connect with: ssh $(id -un)@<address>"
