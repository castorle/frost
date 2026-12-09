#!/bin/sh
# Variables de la palette (accent, surface…) définies par le fichier sourcé plus bas
# shellcheck disable=SC2154
# Thèmes hors session aux couleurs actuelles de frost : écran de connexion SDDM et
# démarrage Plymouth. À lancer en tant qu'utilisateur (sudo est demandé pour installer) ;
# à relancer pour reprendre un nouveau fond ou de nouvelles couleurs.
#   install-system-themes.sh --test       prépare les deux thèmes (~/.cache/frost) et
#                                         montre l'écran de connexion, sans installer
#   install-system-themes.sh [--sddm] [--plymouth]   installe (les deux par défaut)
# Retour arrière : sudo rm /etc/sddm.conf.d/frost.conf
#                  sudo plymouth-set-default-theme -R cachyos
set -e
repo=$(cd "$(dirname "$0")/.." && pwd)
pal=$HOME/.local/state/frost/system-themes.conf
build=$HOME/.cache/frost/system-themes
[ -f "$pal" ] || { echo "Palette absente ($pal) : le shell frost doit avoir tourné une fois."; exit 1; }
# Palette générée par matugen (matugen/templates/system-themes.conf) : accent, surface…
# shellcheck source=/dev/null
. "$pal"

test=0; sddm=0; plymouth=0
for a in "$@"; do
    case $a in
        --test) test=1 ;;
        --sddm) sddm=1 ;;
        --plymouth) plymouth=1 ;;
        *) echo "Option inconnue : $a"; exit 1 ;;
    esac
done
[ $test = 0 ] && [ $sddm = 0 ] && [ $plymouth = 0 ] && sddm=1 && plymouth=1

# Icône Lucide (components/icons.js) en SVG, au trait de la couleur donnée
icon() {
    python3 -I - "$repo/components/icons.js" "$1" "$2" "$3" <<'PY'
import re, sys
js, name, color, out = sys.argv[1:]
d = re.search(r'"%s": "([^"]+)"' % re.escape(name), open(js).read()).group(1)
open(out, "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="{color}" '
                     f'stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="{d}"/></svg>\n')
PY
}

# ── Écran de connexion (SDDM) ─────────────────────────────────────────────────
s=$build/sddm/frost
mkdir -p "$s/icons"
cp -f "$repo/apps/sddm/frost/Main.qml" "$repo/apps/sddm/frost/metadata.desktop" "$s/"
printf '[General]\naccent=%s\nonAccent=%s\nsurface=%s\ntext=%s\ntextMuted=%s\nerror=%s\n' \
    "$accent" "$onAccent" "$surface" "$text" "$textMuted" "$error" > "$s/theme.conf"
# Même fond que le shell (services/Wallpaper.qml) : celui choisi, sinon le premier du
# dossier des fonds (cas d'une installation neuve, où aucun fond n'a encore été choisi)
wallpaper=$(jq -r '.wallpaper // ""' "$repo/config/state.json" 2>/dev/null || true)
if [ ! -f "$wallpaper" ]; then
    walldir=$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Images")/Wallpapers
    wallpaper=$(find "$walldir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n 1)
fi
if [ -f "$wallpaper" ]; then
    echo "Fond de l'écran de connexion : ${wallpaper#"$HOME"/}"
    magick "$wallpaper" -resize 1920x1080^ -gravity center -extent 1920x1080 -quality 90 "$s/background.jpg"
else
    echo "Aucun fond trouvé : écran de connexion en couleur unie."
    magick -size 1920x1080 "xc:$surface" "$s/background.jpg"
fi
[ -f "$HOME/.face" ] && magick "$HOME/.face" -resize 256x256^ -gravity center -extent 256x256 "$s/avatar.png"
font=$HOME/.local/share/fonts/Manrope
[ -f "$font/Manrope[wght].ttf" ] && cp -f "$font/Manrope[wght].ttf" "$s/Manrope.ttf" && cp -f "$font/OFL.txt" "$s/Manrope-OFL.txt"
icon arrow-right "$onAccent" "$s/icons/arrow-right.svg"
for i in moon rotate-ccw power; do icon "$i" "$text" "$s/icons/$i.svg"; done

# ── Démarrage (Plymouth) ──────────────────────────────────────────────────────
p=$build/plymouth/frost
mkdir -p "$p"
cp -f "$repo/apps/plymouth/frost/frost.plymouth" "$p/"
f() { awk -v v="$1" 'BEGIN { printf "%.3f", v / 255 }'; }
set -- $surface_rgb; sr=$(f "$1"); sg=$(f "$2"); sb=$(f "$3")
set -- $text_rgb; tr=$(f "$1"); tg=$(f "$2"); tb=$(f "$3")
sed -e "s/@SURFACE_R@/$sr/g; s/@SURFACE_G@/$sg/g; s/@SURFACE_B@/$sb/g" \
    -e "s/@TEXT_R@/$tr/g; s/@TEXT_G@/$tg/g; s/@TEXT_B@/$tb/g" \
    "$repo/apps/plymouth/frost/frost.script" > "$p/frost.script"
python3 -I - "$repo/components/icons.js" "$accent" "$p/logo.svg" <<'PY'
import re, sys
js, color, out = sys.argv[1:]
d = re.search(r'"archlinux": "([^"]+)"', open(js).read()).group(1)
open(out, "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="{color}" d="{d}"/></svg>\n')
PY
rsvg-convert -w 112 -h 112 "$p/logo.svg" -o "$p/logo.png"
magick -size 12x12 xc:none -fill "$accent" -draw "circle 6,6 6,1" "$p/dot.png"

if [ $test = 1 ]; then
    sddm-greeter-qt6 --test-mode --theme "$s"
    exit 0
fi

# ── Installation ──────────────────────────────────────────────────────────────
if [ $sddm = 1 ]; then
    sudo mkdir -p /usr/share/sddm/themes/frost /etc/sddm.conf.d
    sudo cp -r "$s/." /usr/share/sddm/themes/frost/
    printf '[Theme]\nCurrent=frost\n' | sudo tee /etc/sddm.conf.d/frost.conf >/dev/null
    echo "Écran de connexion installé (visible à la prochaine déconnexion)."
fi
if [ $plymouth = 1 ]; then
    sudo mkdir -p /usr/share/plymouth/themes/frost
    sudo cp "$p/frost.plymouth" "$p/frost.script" "$p/logo.png" "$p/dot.png" /usr/share/plymouth/themes/frost/
    # -R : reconstruit l'initramfs (mkinitcpio), où Plymouth lit son thème
    sudo plymouth-set-default-theme -R frost
    echo "Démarrage installé (visible au prochain démarrage)."
fi
