#!/bin/sh
# NordVPN pour le module VPN de frost (centre de contrôle, Paramètres → VPN) : appli
# officielle en ligne de commande et son démon (paquet AUR nordvpn-bin), service système,
# accès par le groupe nordvpn, retour de la connexion au compte géré par frost (sans
# terminal). Lancé par Paramètres → VPN → Installer, ou par install.sh. Relançable ;
# sudo est demandé.
set -e

here=$(cd "$(dirname "$0")" && pwd)
user=$(id -un)
in_group() { id -nG "$@" | tr ' ' '\n' | grep -qx nordvpn; }

if ! command -v nordvpn >/dev/null 2>&1; then
    echo "→ Paquet nordvpn-bin (AUR)"
    # Une ancienne installation laisse ses caches (liste des serveurs et des pays) dans
    # /var/lib/nordvpn/data, sans paquet propriétaire : pacman refuserait de les remplacer
    paru -S --needed --overwrite '/var/lib/nordvpn/data/*' nordvpn-bin
fi

echo "→ Service nordvpnd, lancé aussi au démarrage du système"
sudo systemctl enable --now nordvpnd.socket nordvpnd.service

if ! in_group "$user"; then
    echo "→ Accès au VPN pour $user (groupe nordvpn)"
    sudo usermod -aG nordvpn "$user"
fi

sh "$here/install-nordvpn-link.sh"

echo
if ! in_group; then
    echo "Déconnecte-toi puis reconnecte-toi : ta session doit prendre le groupe nordvpn."
    echo "Ensuite : centre de contrôle (Super + A) → VPN → Se connecter."
else
    echo "Prêt : centre de contrôle (Super + A) → VPN → Se connecter."
fi
qs -c frost ipc call vpn refresh >/dev/null 2>&1 || true
