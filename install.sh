#!/usr/bin/env bash
# Installeur de frost (shell Quickshell pour Hyprland, CachyOS) : installe les paquets,
# met le shell en place et configure tout, étape par étape. Voir README.md.
#
#   ./install.sh             chaque étape demande confirmation
#   ./install.sh --yes       accepte toutes les étapes (sauf celles qui demandent un choix)
#   ./install.sh --dry-run   affiche ce qui serait fait, sans rien modifier
#
# Relançable : ce qui est déjà en place n'est pas refait. Tout fichier modifié est d'abord
# copié dans ~/.local/state/frost/install-backup/<date>/.
set -uo pipefail

REPO=$(cd "$(dirname "$0")" && pwd)
DEST=$HOME/.config/quickshell/frost
HYPR=$HOME/.config/hypr
BACKUP=$HOME/.local/state/frost/install-backup/$(date +%Y-%m-%d_%H%M%S)
YES=0
DRY=0
for a in "$@"; do
    case $a in
        --yes) YES=1 ;;
        --dry-run) DRY=1 ;;
        -h | --help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "Option inconnue : $a"; exit 1 ;;
    esac
done

# ── Outils ───────────────────────────────────────────────────────────────────

bold=$'\033[1m'; dim=$'\033[2m'; accent=$'\033[38;5;117m'; red=$'\033[31m'; reset=$'\033[0m'
n=0

# step <titre> <explication> : 0 si l'étape doit être faite
step() {
    n=$((n + 1))
    printf '\n%s%s── %d. %s%s\n%s%s%s\n' "$bold" "$accent" "$n" "$1" "$reset" "$dim" "$2" "$reset"
    [ $DRY = 1 ] && return 0
    [ $YES = 1 ] && return 0
    printf 'Faire cette étape ? [O/n] '
    read -r r
    [ -z "$r" ] || [ "$r" = o ] || [ "$r" = O ]
}

info() { printf '   %s\n' "$*"; }
warn() { printf '   %s%s%s\n' "$red" "$*" "$reset"; }

# run <commande…> : exécutée, ou affichée en --dry-run
run() {
    if [ $DRY = 1 ]; then
        printf '   %s> %s%s\n' "$dim" "$*" "$reset"
    else
        "$@"
    fi
}

# Copie de sauvegarde d'un fichier existant (une fois par exécution)
backup() {
    [ -e "$1" ] || return 0
    local rel=${1#"$HOME"/}
    [ -e "$BACKUP/$rel" ] && return 0
    run mkdir -p "$(dirname "$BACKUP/$rel")"
    run cp -a "$1" "$BACKUP/$rel"
}

# materialize <chemin> : remplace chaque lien symbolique du chemin (sous $HOME) par une
# copie de ce qu'il vise. Certains rices (caelestia…) lient ~/.config/fish, fastfetch,
# hypr… vers leur propre dépôt : sans ça, on écrirait dans ce dépôt, et la sauvegarde
# ne garderait que le lien.
materialize() {
    local rest=${1#"$HOME"/} p=$HOME part target
    [ "$rest" = "$1" ] && return 0
    local IFS=/
    for part in $rest; do
        p=$p/$part
        [ -L "$p" ] || continue
        target=$(readlink -f "$p")
        info "lien vers ${target/#$HOME/\~} remplacé par une copie : ${p/#$HOME/\~}"
        backup "$p"
        [ $DRY = 1 ] && continue
        rm "$p"
        [ -e "$target" ] && cp -a --dereference "$target" "$p"
    done
}

# add_block <fichier> <marqueur> <texte> : ajoute le texte en fin de fichier s'il n'y est pas
add_block() {
    local file=$1 marker=$2 text=$3
    materialize "$file"
    if [ -f "$file" ] && grep -qF -- "$marker" "$file"; then
        info "déjà en place : ${file/#$HOME/\~}"
        return 0
    fi
    backup "$file"
    info "ajout dans ${file/#$HOME/\~}"
    if [ $DRY = 1 ]; then
        printf '%s\n' "$text" | sed "s/^/   ${dim}+ /;s/\$/${reset}/"
    else
        mkdir -p "$(dirname "$file")"
        printf '\n%s\n' "$text" >> "$file"
    fi
}

# write_file <fichier> <texte> : remplace le fichier (sauvegardé) si son contenu diffère
write_file() {
    local file=$1 text=$2
    materialize "$file"
    if [ -f "$file" ] && [ "$(cat "$file")" = "$text" ]; then
        info "déjà en place : ${file/#$HOME/\~}"
        return 0
    fi
    backup "$file"
    info "écrit : ${file/#$HOME/\~}"
    [ $DRY = 1 ] && return 0
    mkdir -p "$(dirname "$file")"
    printf '%s\n' "$text" > "$file"
}

has() { command -v "$1" >/dev/null 2>&1; }

# ── 0. Vérifications ─────────────────────────────────────────────────────────

printf '%s%sfrost%s : installation%s\n' "$bold" "$accent" "$reset$bold" "$reset"
# Version du dépôt utilisé (une copie ancienne sur une clé USB n'installe pas les derniers fichiers)
version=$(git -C "$REPO" log -1 --format='%h du %cd' --date=format:'%d/%m/%Y %H:%M' 2>/dev/null)
[ -n "$version" ] && printf '%sversion : %s (%s)%s\n' "$dim" "$version" "${REPO/#$HOME/\~}" "$reset"
[ -n "$(git -C "$REPO" status --porcelain 2>/dev/null)" ] && printf '%s(avec des modifications non commitées)%s\n' "$dim" "$reset"
[ $DRY = 1 ] && printf '%s(essai à blanc : rien ne sera modifié)%s\n' "$dim" "$reset"

if [ "$(id -u)" = 0 ]; then
    echo "À lancer en tant qu'utilisateur, pas root (sudo est demandé quand il faut)."
    exit 1
fi
if ! has pacman; then
    echo "Système non pris en charge : frost vise CachyOS / Arch (pacman)."
    exit 1
fi

# ── 1. Paquets ───────────────────────────────────────────────────────────────

# Shell et ses outils (dépôts CachyOS et AUR, installés par paru)
# aur/ : le dépôt cachyos a noctalia-qs (fork, « provides » quickshell-git) que pacman préférerait
PKG_SHELL=(aur/quickshell-git hyprland hyprsunset hypridle hyprlock hyprpicker matugen cliphist wl-clipboard grim slurp
    satty tesseract tesseract-data-fra tesseract-data-eng gpu-screen-recorder jq curl rsync
    brightnessctl cava wtype xdg-user-dirs xdg-utils zenity pavucontrol-qt pacman-contrib playerctl libnotify imagemagick librsvg
    networkmanager bluez-utils upower power-profiles-daemon pipewire pipewire-pulse wireplumber
    xdg-desktop-portal-hyprland)
# Thème du bureau : terminal, fichiers, icônes, polices, curseur, applis Qt
PKG_DESKTOP=(kitty fish starship eza fastfetch btop thunar tumbler ffmpegthumbnailer webp-pixbuf-loader poppler-glib thunar-archive-plugin file-roller 7zip zip unzip ffmpeg libheif xfconf mactahoe-icon-theme-git papirus-icon-theme
    ttf-jetbrains-mono-nerd apple_cursor qt6ct-kde darkly-bin xdg-desktop-portal-gtk adw-gtk-theme)
# Applis thémées par frost (facultatives)
PKG_APPS=(vscodium-bin vesktop-bin obsidian zen-browser-bin spicetify-cli jupyter-notebook)

if step "Paquets" "Installe avec paru ce qui manque : le shell et ses outils, puis le thème du bureau (terminal, Thunar, icônes, polices, curseur macOS, qt6ct-kde)."; then
    if ! has paru; then
        info "paru absent : installation depuis les dépôts CachyOS"
        run sudo pacman -S --needed paru
    fi
    run paru -S --needed "${PKG_SHELL[@]}" "${PKG_DESKTOP[@]}"
    if [ $DRY = 1 ] || [ $YES = 1 ]; then
        apps=1
    else
        printf '   Installer aussi les applis thémées (VSCodium, Vesktop, Obsidian, Zen, Spicetify, Jupyter) ? [o/N] '
        read -r r
        [ "$r" = o ] || [ "$r" = O ] && apps=1 || apps=0
    fi
    [ "$apps" = 1 ] && run paru -S --needed "${PKG_APPS[@]}"
fi

# Versions testées (services/Versions.qml, source unique) : quickshell-git et Hyprland
# évoluent sans prévenir, une version plus récente peut casser une partie du shell
tested=$(sed -n 's/.*tested: ({ quickshell: "\([0-9.]*\)", hyprland: "\([0-9.]*\)" }).*/\1 \2/p' "$REPO/services/Versions.qml")
if [ -n "$tested" ] && has qs && has Hyprland; then
    t_qs=${tested% *} t_hypr=${tested#* }
    v_qs=$(qs --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+' | head -n1)
    v_hypr=$(Hyprland --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1)
    info "versions : Quickshell ${v_qs:-?} (testé : $t_qs), Hyprland ${v_hypr:-?} (testé : $t_hypr)"
    { [ -n "$v_qs" ] && [ "$v_qs" != "$t_qs" ]; } || { [ -n "$v_hypr" ] && [ "$v_hypr" != "$t_hypr" ]; } &&
        warn "version différente de celle testée : si quelque chose casse, voir « qs log -c frost »"
fi

# ── 2. Police Manrope ────────────────────────────────────────────────────────

FONT=$HOME/.local/share/fonts/Manrope
if step "Police Manrope" "Police de l'interface. Ses paquets AUR sont cassés : téléchargée depuis Google Fonts (licence OFL) dans ~/.local/share/fonts/Manrope."; then
    if [ -f "$FONT/Manrope[wght].ttf" ]; then
        info "déjà installée"
    else
        run mkdir -p "$FONT"
        run curl -fL --max-time 120 -o "$FONT/Manrope[wght].ttf" "https://github.com/google/fonts/raw/main/ofl/manrope/Manrope%5Bwght%5D.ttf"
        run curl -fL --max-time 60 -o "$FONT/OFL.txt" "https://github.com/google/fonts/raw/main/ofl/manrope/OFL.txt"
        run fc-cache -f "$FONT"
    fi
fi

# ── 3. Fichiers du shell ─────────────────────────────────────────────────────

if step "Fichiers du shell" "Met frost dans ${DEST/#$HOME/\~} (Quickshell le lance par « qs -c frost »). Les fichiers retirés du dépôt y sont aussi retirés."; then
    if [ "$REPO" = "$DEST" ]; then
        info "le dépôt est déjà à sa place"
    else
        if [ -e "$DEST" ]; then
            warn "${DEST/#$HOME/\~} existe déjà : copie de sauvegarde avant remplacement"
            run mkdir -p "$BACKUP"
            run cp -a "$DEST" "$BACKUP/frost-precedent"
        fi
        run mkdir -p "$DEST"
        # --delete : un fichier QML retiré du dépôt ne doit pas rester dans le module
        # (import qs.<dossier> charge tout le dossier). L'ancienne copie est sauvegardée
        # juste au-dessus ; l'état de la machine et les fichiers générés sont gardés.
        run rsync -a --delete --exclude config/state.json --exclude .qmlls.ini "$REPO/" "$DEST/"
    fi
fi

# ── 4. Hyprland ──────────────────────────────────────────────────────────────

if step "Hyprland" "Toute la config Hyprland vient de frost (hypr/) : ~/.config/hypr/hyprland.lua la charge, rien d'autre. Une config existante (end-4 ou autre) est d'abord copiée en entier dans la sauvegarde."; then
    LOADER='-- Hyprland : toute la configuration est dans le dépôt frost (hypr/hyprland.lua).
local config = os.getenv("HOME") .. "/.config/quickshell/frost/hypr/hyprland.lua"
local ok, err = pcall(dofile, config)
if not ok then
    -- Secours si frost est absent ou cassé : terminal, fermeture, sortie
    hl.bind("SUPER + T", hl.dsp.exec_cmd("kitty"))
    hl.bind("SUPER + Q", hl.dsp.window.close())
    hl.bind("CTRL + SHIFT + ALT + SUPER + Delete", hl.dsp.exec_cmd("loginctl terminate-session '"''"'"))
    hl.on("hyprland.start", function()
        hl.exec_cmd("notify-send -a frost -i dialog-warning -u critical '"'Config frost introuvable'"' " .. string.format("%q", tostring(err)))
    end)
end'
    materialize "$HYPR"
    if [ -f "$HYPR/hyprland.lua" ] && grep -qF "quickshell/frost/hypr/hyprland.lua" "$HYPR/hyprland.lua"; then
        info "déjà en place : ${HYPR/#$HOME/\~}/hyprland.lua"
    else
        if [ -d "$HYPR" ] && [ -n "$(ls -A "$HYPR")" ]; then
            info "ancienne config copiée dans ${BACKUP/#$HOME/\~}/hypr, puis retirée"
            run mkdir -p "$BACKUP"
            run cp -a "$HYPR" "$BACKUP/hypr"
            run find "$HYPR" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
        fi
        write_file "$HYPR/hyprland.lua" "$LOADER"
    fi
fi

# ── 5. Terminal ──────────────────────────────────────────────────────────────

if step "Terminal" "kitty en verre dépoli aux couleurs du shell (onglets en pilules), fish sans message d'accueil avec le prompt starship en pastilles, thème btop, fastfetch avec le logo Arch."; then
    add_block "$HOME/.config/kitty/kitty.conf" "frost/kitty-colors.conf" \
'# frost : toutes les couleurs, accent et clair / sombre du shell (généré par matugen)
include ~/.local/state/frost/kitty-colors.conf
# frost : opacité réglée par « Transparence des applis » (Paramètres → Verre et animations)
include ~/.local/state/frost/kitty-glass.conf
dynamic_background_opacity yes
# frost : onglets en pilules arrondies, affichés à partir de deux onglets
tab_bar_edge top
tab_bar_style powerline
tab_powerline_style round
tab_bar_min_tabs 2
tab_title_template " {title[:30]} "
active_tab_font_style bold'
    BTOP=$HOME/.config/btop/btop.conf
    if [ -f "$BTOP" ] && grep -q '^color_theme = "frost"' "$BTOP"; then
        info "déjà en place : btop"
    elif [ -f "$BTOP" ]; then
        backup "$BTOP"
        run sed -i 's/^color_theme = .*/color_theme = "frost"/' "$BTOP"
    else
        write_file "$BTOP" 'color_theme = "frost"
theme_background = false'
    fi
    write_file "$HOME/.config/fastfetch/config.jsonc" "$(cat "$REPO/apps/fastfetch/config.jsonc")"
    # fish sans message d'accueil et prompt starship en pastilles, dans conf.d : config.fish
    # reste à toi (conda init, PATH, alias…)
    write_file "$HOME/.config/fish/conf.d/frost.fish" "$(cat "$REPO/apps/fish/frost.fish")"
    FISH=$HOME/.config/fish/config.fish
    if [ -f "$FISH" ] && head -n 1 "$FISH" | grep -q '^# frost : config fish'; then
        # Ancienne version de frost, qui écrivait tout config.fish : rendu à toi, vide.
        # Ce que tu y avais avant est dans les sauvegardes de l'installeur.
        materialize "$FISH"
        backup "$FISH"
        info "config.fish rendu à toi (la config frost est dans conf.d/frost.fish)"
        [ $DRY = 1 ] || printf '# Ta config fish (conda, PATH, alias…). Celle de frost : conf.d/frost.fish\n' > "$FISH"
        old=$(find "$HOME/.local/state/frost/install-backup" -path '*/.config/fish/config.fish' 2>/dev/null | sort | head -n 1)
        [ -n "$old" ] && [ "$(head -n 1 "$old")" != "# frost : config fish (installée par install.sh, étape Terminal)" ] &&
            info "ta config fish d'avant frost : ${old/#$HOME/\~}"
    elif [ -f "$FISH" ] && grep -qE '^[[:space:]]*fastfetch([[:space:]]|$)' "$FISH"; then
        # Accueil fastfetch laissé par un autre rice (caelestia…) : mis en commentaire, le reste
        # du fichier n'est pas touché
        materialize "$FISH"
        backup "$FISH"
        info "fastfetch à l'ouverture du terminal mis en commentaire dans config.fish"
        run sed -i -E 's/^([[:space:]]*fastfetch([[:space:]]|$).*)/# (frost) \1/' "$FISH"
    fi
    write_file "$HOME/.config/starship.toml" "$(cat "$REPO/apps/starship/starship.toml")"
    # Accueil et prompt laissés dans functions/ par un autre rice ou par CachyOS
    # (fish_greeting.fish y lance fastfetch) : mis de côté, conf.d/frost.fish suffit
    for f in fish_greeting fish_prompt fish_right_prompt; do
        file=$HOME/.config/fish/functions/$f.fish
        [ -e "$file" ] || [ -L "$file" ] || continue
        materialize "$file"
        backup "$file"
        info "mis de côté : ${file/#$HOME/\~} (copie dans la sauvegarde)"
        run rm -f "$file"
    done
fi

# ── 6. Bureau ────────────────────────────────────────────────────────────────

if step "Bureau" "Police, curseur macOS et mode sombre (GTK), Thunar comme gestionnaire de fichiers sous Hyprland, archives ouvertes par File Roller, menus « Convertir » (images, son, vidéo) au clic droit de Thunar, sélecteur de fichiers GTK (le portail KDE bloquait le démarrage), applis Qt et KDE aux couleurs de frost (qt6ct-kde)."; then
    run gsettings set org.gnome.desktop.interface font-name 'Manrope Medium 11'
    run gsettings set org.gnome.desktop.interface color-scheme prefer-dark
    run gsettings set org.gnome.desktop.interface cursor-theme macOS
    run gsettings set org.gnome.desktop.interface cursor-size 24
    write_file "$HOME/.icons/default/index.theme" '[Icon Theme]
Inherits=macOS'
    has xfconf-query && run xfconf-query -c thunar -p /last-menubar-visible -n -t bool -s false
    write_file "$HOME/.config/hyprland-mimeapps.list" '# frost : applis par défaut sous Hyprland seulement (Plasma garde mimeapps.list)
[Default Applications]
inode/directory=thunar.desktop
application/zip=org.gnome.FileRoller.desktop
application/x-7z-compressed=org.gnome.FileRoller.desktop
application/x-rar=org.gnome.FileRoller.desktop
application/vnd.rar=org.gnome.FileRoller.desktop
application/x-tar=org.gnome.FileRoller.desktop
application/x-compressed-tar=org.gnome.FileRoller.desktop
application/x-bzip2-compressed-tar=org.gnome.FileRoller.desktop
application/x-xz-compressed-tar=org.gnome.FileRoller.desktop
application/x-zstd-compressed-tar=org.gnome.FileRoller.desktop
application/gzip=org.gnome.FileRoller.desktop
application/x-bzip2=org.gnome.FileRoller.desktop
application/x-xz=org.gnome.FileRoller.desktop
application/zstd=org.gnome.FileRoller.desktop'
    backup "$HOME/.config/Thunar/uca.xml"
    run sh "$DEST/tools/install-thunar-actions.sh"
    write_file "$HOME/.config/xdg-desktop-portal/hyprland-portals.conf" '[preferred]
default = hyprland;gtk
# frost : sélecteur GTK (thémé par frost). Le portail KDE, démarré au lancement, bloquait
# le service de portails 15 s (attente mutuelle avec qt6ct)
org.freedesktop.impl.portal.FileChooser = gtk'
    # Config qt6ct déjà faite pour frost (palette Frost.colors) : gardée telle quelle.
    # Une autre (Noctalia, end-4…) est sauvegardée puis remplacée : elle pointerait vers
    # la palette d'un autre shell et laisserait les applis Qt sans les couleurs de frost.
    if grep -qs 'Frost.colors' "$HOME/.config/qt6ct/qt6ct.conf"; then
        info "déjà présent : qt6ct.conf (non modifié)"
    else
        write_file "$HOME/.config/qt6ct/qt6ct.conf" "[Appearance]
color_scheme_path=$HOME/.local/share/color-schemes/Frost.colors
custom_palette=true
icon_theme=MacTahoe-Frost-Dark
standard_dialogs=xdgdesktopportal
style=Darkly

[Fonts]
fixed=\"JetBrainsMono Nerd Font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\"
general=\"Manrope,10,-1,5,500,0,0,0,0,0,0,0,0,0,0,1\""
    fi
fi

# ── 7. Applis thémées ────────────────────────────────────────────────────────

if step "Applis thémées" "VSCodium (thème Frost), Vesktop (verre dépoli), Obsidian (snippet), Spotify (Spicetify), raccourci Jupyter Notebook. Zen se règle tout seul. Seulement pour les applis installées."; then
    if has codium; then
        run sh "$DEST/tools/install-vscodium-theme.sh"
        VS=$HOME/.config/VSCodium/User/settings.json
        backup "$VS"
        # settings.json a souvent des commentaires (JSONC) : modifié en place, commentaires gardés
        run python3 -I "$DEST/tools/set-vscodium-theme.py" "$VS"
    else
        info "VSCodium absent"
    fi

    VK=$HOME/.config/vesktop/settings/settings.json
    if pgrep -x vesktop >/dev/null || pgrep -f "vesktop/app.asar" >/dev/null; then
        warn "Vesktop est ouvert : ferme-le puis relance cette étape (il réécrirait ses réglages)"
    elif [ -f "$VK" ]; then
        backup "$VK"
        run python3 -I - "$VK" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
themes = d.get("enabledThemes", [])
if "frost.theme.css" not in themes:
    themes.append("frost.theme.css")
d["enabledThemes"] = themes
d["transparent"] = True
open(p, "w").write(json.dumps(d, indent=4, ensure_ascii=False))
PY
    elif has vesktop; then
        info "Vesktop : lance-le une fois, puis relance cette étape"
    fi

    OBS=$HOME/.config/obsidian/obsidian.json
    if [ -f "$OBS" ]; then
        jq -r '.vaults[].path' "$OBS" | while IFS= read -r v; do
            [ -d "$v/.obsidian" ] || continue
            backup "$v/.obsidian/appearance.json"
            run python3 -I - "$v/.obsidian/appearance.json" <<'PY'
import json, os, sys
p = sys.argv[1]
d = json.load(open(p)) if os.path.exists(p) else {}
d["theme"] = "system"
d.pop("accentColor", None)
s = d.get("enabledCssSnippets", [])
if "frost" not in s:
    s.append("frost")
d["enabledCssSnippets"] = s
open(p, "w").write(json.dumps(d, indent=2, ensure_ascii=False))
PY
        done
    fi

    # Jupyter : remplace le raccourci du paquet (même nom) pour rouvrir le serveur déjà lancé
    if has jupyter; then
        write_file "$HOME/.local/share/applications/jupyter-notebook.desktop" "[Desktop Entry]
Type=Application
Name=Jupyter Notebook
Comment=Carnets Python dans le navigateur
Exec=sh $DEST/tools/jupyter-notebook.sh
Icon=jupyter
Terminal=false
Categories=Development;
Keywords=python;notebook;ipython;jupyter;"
    else
        info "Jupyter Notebook absent"
    fi

    if has spicetify; then
        if flatpak info com.spotify.Client >/dev/null 2>&1; then
            info "Spotify Flatpak : sudo est demandé pour rendre ses fichiers modifiables"
            run sh "$DEST/tools/spicetify-flatpak.sh"
        else
            run spicetify config current_theme frost color_scheme frost
            run sh -c 'spicetify backup apply -n || spicetify restore backup apply -n'
        fi
    fi
fi

# ── 8. Type de machine ───────────────────────────────────────────────────────

STATE=$DEST/config/state.json
if step "Type de machine" "Fixe ou portable : batterie, luminosité, profils d'énergie, VR. Modifiable ensuite dans Paramètres → Machine et synchro."; then
    if [ $DRY = 1 ]; then
        machine=""
    else
        printf '   Ce PC est-il un [f]ixe, un [p]ortable, ou [d]étecté automatiquement (batterie) ? [d] '
        read -r r
        case $r in f | F) machine=fixe ;; p | P) machine=portable ;; *) machine="" ;; esac
    fi
    backup "$STATE"
    if [ $DRY = 1 ]; then
        info "state.json : machine = (réponse)"
    elif [ -f "$STATE" ]; then
        tmp=$(mktemp)
        jq --arg m "$machine" '.machine = $m' "$STATE" > "$tmp" && mv "$tmp" "$STATE"
    else
        mkdir -p "$(dirname "$STATE")"
        jq -n --arg m "$machine" '{machine: $m}' > "$STATE"
    fi
    info "machine : ${machine:-détectée automatiquement}"
fi

# ── 9. Lancement ─────────────────────────────────────────────────────────────

if step "Lancement" "Recharge Hyprland et démarre frost (à la place d'un shell déjà lancé). Le shell génère alors les couleurs de toutes les applis."; then
    if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        info "pas dans une session Hyprland : frost démarrera à la prochaine connexion"
    else
        run hyprctl reload
        run pkill -KILL -f '^(qs -c (ii|frost)|/usr/bin/quickshell)$'
        run sleep 0.5
        run hyprctl dispatch 'hl.dsp.exec_cmd("qs -c frost")'
        info "frost démarre ; les couleurs des applis sont prêtes quelques secondes après"
    fi
fi

# ── 10. Écran de connexion et démarrage ─────────────────────────────────────

if step "Écran de connexion et démarrage (facultatif)" "Thème SDDM en verre dépoli et écran de démarrage Plymouth aux couleurs du moment. sudo est demandé ; l'initramfs est reconstruit. À faire une fois frost lancé (il fournit la palette)."; then
    if [ $DRY = 0 ] && [ ! -f "$HOME/.local/state/frost/system-themes.conf" ]; then
        info "attente de la palette générée par le shell…"
        for _ in $(seq 20); do [ -f "$HOME/.local/state/frost/system-themes.conf" ] && break; sleep 1; done
    fi
    run sh "$DEST/tools/install-system-themes.sh"
fi

# ── 11. Limite de charge (portable) ─────────────────────────────────────────

if { ls /sys/class/power_supply/BAT*/charge_control_end_threshold || ls /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; } >/dev/null 2>&1 &&
    step "Limite de charge (facultatif)" "Batterie arrêtée à 60, 80 ou 90 % (ou mode conservation des Lenovo IdeaPad, vers 80 %) : elle vieillit moins vite. Réglable ensuite dans Paramètres → Machine et synchro. sudo est demandé une fois (règle udev)."; then
    run sh "$DEST/tools/install-battery-limit.sh"
fi

# ── 12. Entretien automatique ───────────────────────────────────────────────

if step "Entretien automatique (facultatif)" "Cache pacman vidé chaque semaine (2 versions gardées par paquet) et instantanés snapper exclus de l'index plocate. sudo est demandé une fois."; then
    run sh "$DEST/tools/install-maintenance.sh"
fi

# ── 13. VPN NordVPN ─────────────────────────────────────────────────────────

if step "VPN NordVPN (facultatif)" "Appli officielle de Nord en ligne de commande (paquet AUR nordvpn-bin) et son service : frost en fait l'interface (centre de contrôle, Paramètres → VPN). sudo est demandé ; un compte NordVPN est nécessaire."; then
    run sh "$DEST/tools/install-nordvpn.sh"
fi

# ── 14. Synchro de fichiers (Syncthing) ─────────────────────────────────────

if step "Synchro de fichiers (facultatif)" "Syncthing synchronise des dossiers entre tes machines, sans serveur ni compte ; frost en fait l'interface (Paramètres → Fichiers synchronisés). Installe syncthing et qrencode, puis démarre le service de l'utilisateur. À faire sur chaque machine. sudo est demandé."; then
    run sh "$DEST/tools/install-syncthing.sh"
fi

# ── 15. Bluetooth Realtek 13d3:3558 ─────────────────────────────────────────

usb_present() {
    local d
    for d in /sys/bus/usb/devices/*; do
        [ "$(cat "$d/idVendor" 2>/dev/null):$(cat "$d/idProduct" 2>/dev/null)" = "$1" ] && return 0
    done
    return 1
}

if usb_present 13d3:3558 &&
    step "Bluetooth Realtek (facultatif)" "Ce PC a une puce Bluetooth Realtek (13d3:3558) que le noyau ne reconnaît pas encore : casque connecté mais muet. Installe un pilote corrigé, recompilé tout seul à chaque mise à jour du noyau (hook pacman), retiré quand le noyau aura le correctif. sudo est demandé ; les en-têtes du noyau sont installés s'il le faut."; then
    run sh "$DEST/tools/install-btusb-realtek.sh"
fi

# ── Fin ──────────────────────────────────────────────────────────────────────

printf '\n%s%sTerminé.%s\n' "$bold" "$accent" "$reset"
[ -d "$BACKUP" ] && printf 'Fichiers d'"'"'origine sauvegardés dans %s\n' "${BACKUP/#$HOME/\~}"
cat <<EOF
À faire ensuite :
  • Super seul : launcher ; Super + I : paramètres ; Super + F1 : tous les raccourcis.
  • Steam (facultatif) : paru -S millennium, puis Steam → Paramètres → Millennium → Thèmes :
    installer « Material », option Color : Matugen.
  • Se déconnecter puis se reconnecter applique tout (variables d'environnement comprises).
  • Revenir à l'ancienne config Hyprland : voir README.md, « Revenir en arrière ».
EOF
