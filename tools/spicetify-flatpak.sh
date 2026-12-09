#!/bin/sh
# Thème Spicetify « frost » sur le Spotify Flatpak (com.spotify.Client) plutôt que sur
# celui de spotify-launcher : remet ce dernier d'origine, rend les fichiers du Flatpak
# modifiables par ton compte (sudo, ACL), pointe Spicetify dessus et applique. Spotify reprend le thème à
# son prochain lancement. Après une mise à jour du Flatpak : spicetify backup apply.
set -e
app=/var/lib/flatpak/app/com.spotify.Client/x86_64/stable/active/files/extra/share/spotify
prefs=$HOME/.var/app/com.spotify.Client/config/spotify/prefs
[ -d "$app" ] || { echo "Spotify Flatpak introuvable ($app)"; exit 1; }
[ -f "$prefs" ] || { echo "Lance une fois le Spotify Flatpak (fichier $prefs absent)."; exit 1; }

# Spotify actuellement visé par Spicetify remis d'origine (sa sauvegarde ne vaut que pour lui)
spicetify -q restore || true
# Écriture pour ton compte seul (ACL), pas pour tous : un fichier de Spotify modifiable
# par n'importe quel compte de la machine, c'est du code exécuté dans ta session.
# « go-w » retire l'écriture pour tous qu'une ancienne version de ce script donnait.
real=$(readlink -f "$app")
sudo chmod -R go-w "$real"
if command -v setfacl >/dev/null; then
    sudo setfacl -m "u:$(id -un):rwx" "$real"
    sudo setfacl -R -m "u:$(id -un):rwX" "$real/Apps"
else
    sudo chown "$(id -un)" "$real"
    sudo chown -R "$(id -un)" "$real/Apps"
fi
spicetify config spotify_path "$app" prefs_path "$prefs" current_theme frost color_scheme frost
spicetify backup apply -n
echo "Thème frost appliqué au Spotify Flatpak (visible au prochain lancement de Spotify)."
