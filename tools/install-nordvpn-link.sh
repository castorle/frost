#!/bin/sh
# Liens nordvpn:// (retour du navigateur après la connexion au compte NordVPN) ouverts par
# tools/nordvpn-link.sh, plutôt que par le lanceur de Nord qui ouvre un terminal. Lancé par
# le shell avant chaque connexion au compte et par tools/install-nordvpn.sh ; relançable.
set -e

here=$(cd "$(dirname "$0")" && pwd)
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
desktop=$apps/frost-nordvpn.desktop
mkdir -p "$apps"

content="[Desktop Entry]
Type=Application
Name=NordVPN (frost)
Comment=Termine la connexion au compte NordVPN ouverte dans le navigateur
Icon=nordvpn
Exec=sh \"$here/nordvpn-link.sh\" %u
MimeType=x-scheme-handler/nordvpn;
NoDisplay=true
Terminal=false"

if [ "$(cat "$desktop" 2>/dev/null)" != "$content" ]; then
    printf '%s\n' "$content" >"$desktop"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database -q "$apps" || true
    fi
fi

if [ "$(xdg-mime query default x-scheme-handler/nordvpn 2>/dev/null)" != frost-nordvpn.desktop ]; then
    xdg-mime default frost-nordvpn.desktop x-scheme-handler/nordvpn
fi
