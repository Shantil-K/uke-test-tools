#!/bin/bash
# Install setup/uke-update to ~/.local/bin and add an "Update and Upgrade"
# launcher to the desktop and the app menu. Run as your user, not root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
desktop=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")

install -Dm755 "$here/uke-update" "$HOME/.local/bin/uke-update"
mkdir -p "$desktop" "$HOME/.local/share/applications"
cat > "$HOME/.local/share/applications/uke-update.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Update and Upgrade
Comment=Upgrade Fedora packages, keeping the installed kernel
Exec=konsole --hide-menubar -e $HOME/.local/bin/uke-update
Icon=system-software-update
Terminal=false
Categories=System;
EOF
install -m755 "$HOME/.local/share/applications/uke-update.desktop" "$desktop/uke-update.desktop"
echo "Installed: $HOME/.local/bin/uke-update and the launcher in $desktop and the app menu."
