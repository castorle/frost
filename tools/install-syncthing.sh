#!/bin/sh
# Syncthing pour les fichiers synchronisés de frost (Paramètres → Fichiers synchronisés) :
# le programme (dépôts Arch/CachyOS), qrencode (QR code de l'identifiant, facultatif) et
# le service de l'utilisateur, lancé aussi à l'ouverture de session. Lancé par install.sh,
# à faire sur chaque machine. Relançable ; sudo est demandé pour les paquets.
set -e

if ! command -v syncthing >/dev/null 2>&1 || ! command -v qrencode >/dev/null 2>&1; then
    echo "→ Paquets syncthing et qrencode"
    paru -S --needed syncthing qrencode
fi

echo "→ Service syncthing.service de l'utilisateur, lancé aussi à l'ouverture de session"
systemctl --user enable --now syncthing.service

echo
echo "Prêt : Paramètres (Super + I) → Fichiers synchronisés."
echo "Sur l'autre machine aussi, puis : ajouter l'appareil sur l'une, accepter sur l'autre, partager un dossier."
qs -c frost ipc call panels settings syncthing >/dev/null 2>&1 || true
