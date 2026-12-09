#!/bin/sh
# Icônes style macOS (MacTahoe) avec les dossiers de la couleur de l'accent, sans sudo :
# thèmes « MacTahoe-Frost-Dark » et « -Light » dans ~/.local/share/icons. Ils ne
# contiennent que les dossiers bleus de MacTahoe recolorés vers la teinte de l'accent
# (places/), et héritent de MacTahoe pour tout le reste, puis de Papirus pour les applis
# que MacTahoe ne couvre pas. Puis thème d'icônes GTK et Qt.
# Usage : icons-accent.sh <accent #rrggbb> <dark|light>
accent=${1:-#56a1d3}
mode=${2:-dark}

python3 -I - "$accent" <<'PY'
import colorsys, glob, os, re, shutil, sys

accent = sys.argv[1].lstrip("#").lower()
home = os.path.expanduser("~")

def find(name):
    # Paquet (mactahoe-icon-theme-git, tenu à jour) d'abord, copie manuelle sinon
    for root in ("/usr/share/icons", f"{home}/.local/share/icons"):
        if os.path.isfile(f"{root}/{name}/index.theme"):
            return f"{root}/{name}"
    return None

def hls(h):
    return colorsys.rgb_to_hls(*(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)))

# Dossiers MacTahoe : bleus de teinte 185° à 215° (centre 205°)
BASE, LOW, HIGH = 205 / 360, 185 / 360, 215 / 360
ah, al, as_ = hls(accent)
gris = as_ < 0.15  # accent sans couleur : dossiers désaturés

def recolor(m):
    h, l, s = hls(m.group(1))
    if s < 0.25 or not LOW <= h <= HIGH:
        return m.group(0)
    h = (ah + h - BASE) % 1
    if gris:
        s *= as_ / 0.6
    r, g, b = colorsys.hls_to_rgb(h, l, s)
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))

hexa = re.compile(r"#([0-9a-fA-F]{6})\b")
court = re.compile(r"#([0-9a-fA-F])([0-9a-fA-F])([0-9a-fA-F])\b")

for variant, src_name, papirus, breeze in (("Dark", "MacTahoe-dark", "Papirus-Dark", "breeze-dark"),
                                           ("Light", "MacTahoe", "Papirus-Light", "breeze")):
    src = find(src_name)
    if not src:
        print(f"   {src_name} absent (paquet mactahoe-icon-theme-git) : icônes inchangées")
        sys.exit(1)
    dest = f"{home}/.local/share/icons/MacTahoe-Frost-{variant}"
    stamp = f"{dest}/.couleur"
    # Accent, source et date du thème MacTahoe : une mise à jour du paquet refait les icônes
    mtime = max((os.path.getmtime(p) for p in (f"{src}/index.theme", f"{src}/places") if os.path.exists(p)), default=0)
    mark = f"{accent} {src} {int(mtime)}"
    if os.path.exists(stamp) and open(stamp).read().strip() == mark:
        continue
    shutil.rmtree(dest, ignore_errors=True)
    os.makedirs(dest)

    index = open(f"{src}/index.theme").read()
    index = re.sub(r"(?m)^Name=.*", f"Name=MacTahoe-Frost-{variant}", index, count=1)
    index = re.sub(r"(?m)^Inherits=.*", f"Inherits={src_name},{papirus},{breeze},hicolor", index, count=1)
    open(f"{dest}/index.theme", "w").write(index)

    for path in glob.glob(f"{src}/places/*/*.svg"):
        name = os.path.basename(path)
        if "blue" in name:  # dossiers volontairement bleus
            continue
        svg = open(path, encoding="utf-8", errors="ignore").read()
        svg = court.sub(lambda m: "#" + "".join(c * 2 for c in m.groups()), svg)
        new = hexa.sub(recolor, svg)
        if new == svg:
            continue
        out = f"{dest}/places/{os.path.basename(os.path.dirname(path))}/{name}"
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, "w", encoding="utf-8").write(new)
    os.symlink("places", f"{dest}/places@2x")
    open(stamp, "w").write(f"{mark}\n")
PY
[ $? = 0 ] || exit 0

theme=MacTahoe-Frost-Dark
[ "$mode" = light ] && theme=MacTahoe-Frost-Light
gsettings set org.gnome.desktop.interface icon-theme "$theme"
qt6ct=$HOME/.config/qt6ct/qt6ct.conf
[ -f "$qt6ct" ] && sed -i "s/^icon_theme=.*/icon_theme=$theme/" "$qt6ct"
exit 0
