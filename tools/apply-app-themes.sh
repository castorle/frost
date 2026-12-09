#!/bin/sh
# Après matugen (services/Appearance.qml) : prévient les applis qui ne relisent pas
# seules les couleurs générées par matugen/config.toml.
# Usage : apply-app-themes.sh <transparence des applis> <accent #rrggbb> <dark|light>
state=$HOME/.local/state/frost

# Transparence des applis ($1, Paramètres → Verre et animations) : kitty (relu sur SIGUSR1, couleurs
# comprises) et Vesktop, dont le thème vient d'être régénéré
sh "$(dirname "$0")/apply-app-opacity.sh" "${1:-0.08}"

# Icônes : MacTahoe (style macOS), dossiers de la couleur de l'accent, variante claire / sombre
[ -n "$2" ] && sh "$(dirname "$0")/icons-accent.sh" "$2" "${3:-dark}"

# Obsidian : snippet copié dans chaque coffre connu (activé dans son appearance.json)
vaults=$HOME/.config/obsidian/obsidian.json
if [ -f "$state/obsidian.css" ] && [ -f "$vaults" ]; then
    jq -r '.vaults[].path' "$vaults" | while IFS= read -r v; do
        [ -d "$v/.obsidian" ] && mkdir -p "$v/.obsidian/snippets" &&
            cp "$state/obsidian.css" "$v/.obsidian/snippets/frost.css"
    done
fi

# Spotify (Spicetify) : thème réappliqué si frost est le thème courant (visible au
# prochain lancement de Spotify, ou après un rechargement)
if command -v spicetify >/dev/null &&
    grep -q '^current_theme *= *frost' "$HOME/.config/spicetify/config-xpui.ini" 2>/dev/null; then
    spicetify -q refresh -n
fi

# Zen : bloc frost du user.js de chaque profil installé remplacé (l'accent n'est plus
# défini ailleurs dans le fichier : la dernière valeur l'emporterait)
zen=$HOME/.config/zen
if [ -f "$state/zen-user.js" ] && [ -f "$zen/installs.ini" ]; then
    sed -n 's/^Default=//p' "$zen/installs.ini" | sort -u | while IFS= read -r prof; do
        [ -d "$zen/$prof" ] || continue
        f=$zen/$prof/user.js
        {
            [ -f "$f" ] && sed '/^\/\/ >>> frost/,/^\/\/ <<< frost/d; /"zen\.theme\.accent-color"/d' "$f"
            cat "$state/zen-user.js"
        } > "$f.frost" && mv "$f.frost" "$f"
    done
fi

# Steam (Millennium) : palette de tout thème installé qui a une option « Matugen »
# (Material-Theme : css/main/colors/matugen.css), relue au prochain lancement de Steam
if [ -f "$state/steam-material.css" ]; then
    for f in "$HOME"/.local/share/Steam/millennium/themes/*/css/main/colors/matugen.css; do
        [ -f "$f" ] && cp "$state/steam-material.css" "$f"
    done
fi

exit 0
