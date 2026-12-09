#!/bin/sh
# Transparence des applis (Paramètres → Verre et animations), de 0 (opaques) à 0,3 : fond de kitty et
# panneaux de Vesktop. La translucidité des autres applis est une règle Hyprland posée
# par services/Design.qml. Relancé après matugen (le thème de Vesktop est régénéré).
t=${1:-0.08}
state=$HOME/.local/state/frost
mkdir -p "$state"
kitty=$(awk -v t="$t" 'BEGIN { v = 1 - t * 2.5; if (v < 0.4) v = 0.4; printf "%.2f", v }')
vesktop=$(awk -v t="$t" 'BEGIN { v = 1 - t * 4.75; if (v < 0.25) v = 0.25; printf "%.2f", v }')

printf 'background_opacity %s\n' "$kitty" > "$state/kitty-glass.conf"
pkill -USR1 -x kitty

css=$HOME/.config/vesktop/themes/frost.theme.css
[ -f "$css" ] && sed -i "s/--frost-alpha: [0-9.]*;/--frost-alpha: $vesktop;/" "$css"
exit 0
