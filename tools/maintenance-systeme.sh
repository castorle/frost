#!/bin/sh
# Nettoyage du système (hors rice), étape par étape : chaque étape demande confirmation.
# À lancer en tant qu'utilisateur ; sudo est demandé quand il faut. Relançable.
#   ~/.config/quickshell/frost/tools/maintenance-systeme.sh
#
# Attention : écrit pour la machine de l'auteur (paquets, tailles et choix de cette
# machine). Il n'est lancé ni par install.sh ni par le shell. Sur une autre machine,
# lis chaque étape avant d'accepter : elles désinstallent des paquets.

ask() {
    printf '\n\033[1m%s\033[0m\n%s\nFaire ? [o/N] ' "$1" "$2"
    read -r r
    [ "$r" = o ] || [ "$r" = O ]
}

if ! ask "Nettoyage écrit pour une machine précise" "Ces étapes visent la machine de l'auteur de frost (paquets, Spotify, GRUB, Avahi). Continuer, en relisant chaque étape ?"; then
    exit 0
fi

if ask "1. Cache des paquets pacman" "Garde seulement la version installée de chaque paquet (~5 Go aujourd'hui)."; then
    sudo paccache -rk1 && sudo paccache -ruk0
fi

if ask "2. Dépendances de compilation orphelines" "appstream-glib boost cli11 eigen nlohmann-json xorg-xcursorgen (~170 Mo)."; then
    sudo pacman -Rns appstream-glib boost cli11 eigen nlohmann-json xorg-xcursorgen
fi

if ask "   Orphelins que tu utilises peut-être" "rust (309 Mo), bun (85 Mo), inkscape (192 Mo) : installés comme dépendances. Garde-les si tu t'en sers."; then
    sudo pacman -Rns rust bun inkscape
fi

if ask "3. Runtimes Flatpak inutilisés" "Anciennes versions de plateformes (KDE 6.10, pilotes GL en double…)."; then
    flatpak uninstall --unused
fi

if ask "4. Spotify en double" "Tu utilises le Spotify Flatpak (thème Spicetify) : retire le paquet spotify et spotify-launcher (~775 Mo)."; then
    sudo pacman -Rns spotify spotify-launcher && rm -rf "$HOME/.local/share/spotify-launcher"
fi

if ask "5. Rapports de plantage" "Anciens coredumps dans /var/lib/systemd/coredump (~100 Mo)."; then
    sudo find /var/lib/systemd/coredump -type f -delete
fi

if ask "6. Menu GRUB : 5 s → 2 s" "3 s de moins à chaque démarrage. Windows reste accessible dans le menu (et par le bouton du menu session)."; then
    sudo sed -i "s/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT='2'/" /etc/default/grub && sudo grub-mkconfig -o /boot/grub/grub.cfg
fi

if ask "7. Découverte réseau Avahi (facultatif)" "Sert à trouver imprimantes et appareils (Chromecast…) sur le réseau. À couper seulement si tu n'en utilises pas."; then
    sudo systemctl disable --now avahi-daemon.service avahi-daemon.socket
fi

printf '\nTerminé.\n'
