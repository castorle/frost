#!/usr/bin/env python3
"""Génère components/icons.js depuis les SVG de lucide-static (icônes au trait)
et de simple-icons (logos pleins).

Chaque icône devient une seule chaîne de tracé SVG (viewBox 24×24) que
components/Icon.qml dessine avec QtQuick.Shapes.

Usage : python3 -I tools/gen-icons.py <package/ de lucide-static> <dossier simple-icons>
Le dossier simple-icons contient les SVG des LOGOS, LICENSE.md et un fichier « version ».
"""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

# Ajouter ici les icônes utilisées par le shell, puis relancer le script.
ICONS = """
sparkles music message-circle notebook-pen layers power lock moon-star log-out
rotate-ccw x info hourglass
wifi wifi-low wifi-high wifi-zero wifi-off bluetooth bluetooth-off bluetooth-connected
volume volume-1 volume-2 volume-x mic mic-off battery battery-low battery-medium
battery-full battery-charging bell bell-off coffee moon sun sun-moon
chevron-right chevron-left chevron-down chevron-up arrow-left check search
refresh-cw trash-2 scan crop app-window monitor video circle-dot timer settings
sliders-horizontal speaker headphones leaf zap scale audio-waveform glasses
play pause skip-back skip-forward
cloud cloud-sun cloud-moon cloud-rain cloud-drizzle cloud-snow cloud-lightning
cloud-fog wind droplets thermometer umbrella
disc-3 calculator smile image palette shuffle keyboard terminal folder send copy
clipboard calendar clock user plus minus eye eye-off
ethernet-port bluetooth-searching monitor-speaker loader-circle triangle-alert
smartphone gamepad-2 mouse laptop watch globe radar arrow-right ellipsis bell-dot package images
shield shield-check shield-off shield-alert map-pin star log-in
folder-sync folder-plus folder-open folder-x qr-code history
""".split()

# Logos pleins (simple-icons, CC0)
LOGOS = ["archlinux"]


def num(v):
    return float(v)


def fmt(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def points(attr):
    vals = [num(v) for v in re.split(r"[\s,]+", attr.strip()) if v]
    return list(zip(vals[0::2], vals[1::2]))


def absolute_start(d):
    """Un « m » relatif en tête de tracé est absolu en SVG, mais plus une fois les
    tracés mis bout à bout : « m6 6 12 12 » devient « M6 6l12 12 »."""
    d = d.strip()
    if not d.startswith("m"):
        return d
    m = re.match(r"m\s*([-+]?[\d.]+(?:e[-+]?\d+)?)[\s,]*([-+]?[\d.]+(?:e[-+]?\d+)?)\s*,?\s*", d)
    rest = d[m.end():]
    if rest and not rest[0].isalpha():
        rest = "l" + rest
    return f"M{m.group(1)} {m.group(2)}" + rest


def element_to_path(el):
    tag = el.tag.split("}")[-1]
    a = el.attrib
    if tag == "path":
        return absolute_start(a["d"])
    if tag in ("circle", "ellipse"):
        cx, cy = num(a["cx"]), num(a["cy"])
        rx = num(a.get("rx", a.get("r")))
        ry = num(a.get("ry", a.get("r")))
        return (f"M{fmt(cx - rx)} {fmt(cy)}a{fmt(rx)} {fmt(ry)} 0 1 0 {fmt(2 * rx)} 0"
                f"a{fmt(rx)} {fmt(ry)} 0 1 0 {fmt(-2 * rx)} 0Z")
    if tag == "line":
        return f"M{a['x1']} {a['y1']}L{a['x2']} {a['y2']}"
    if tag in ("polyline", "polygon"):
        pts = points(a["points"])
        d = "M" + "L".join(f"{fmt(x)} {fmt(y)}" for x, y in pts)
        return d + ("Z" if tag == "polygon" else "")
    if tag == "rect":
        x, y = num(a.get("x", 0)), num(a.get("y", 0))
        w, h = num(a["width"]), num(a["height"])
        rx = num(a.get("rx", a.get("ry", 0)))
        ry = num(a.get("ry", a.get("rx", 0)))
        rx, ry = min(rx, w / 2), min(ry, h / 2)
        if rx == 0 or ry == 0:
            return f"M{fmt(x)} {fmt(y)}h{fmt(w)}v{fmt(h)}h{fmt(-w)}Z"
        arc = f"A{fmt(rx)} {fmt(ry)} 0 0 1"
        return (f"M{fmt(x + rx)} {fmt(y)}H{fmt(x + w - rx)}{arc} {fmt(x + w)} {fmt(y + ry)}"
                f"V{fmt(y + h - ry)}{arc} {fmt(x + w - rx)} {fmt(y + h)}H{fmt(x + rx)}"
                f"{arc} {fmt(x)} {fmt(y + h - ry)}V{fmt(y + ry)}{arc} {fmt(x + rx)} {fmt(y)}Z")
    raise ValueError(f"élément SVG non géré : {tag}")


def main():
    pkg = Path(sys.argv[1])
    version = json.loads((pkg / "package.json").read_text())["version"]
    out = {}
    missing = []
    for name in ICONS:
        f = pkg / "icons" / f"{name}.svg"
        if not f.exists():
            missing.append(name)
            continue
        root = ET.parse(f).getroot()
        out[name] = "".join(element_to_path(el) for el in root)
    brands = Path(sys.argv[2])
    filled = []
    for name in LOGOS:
        f = brands / f"{name}.svg"
        if not f.exists():
            missing.append(name)
            continue
        root = ET.parse(f).getroot()
        out[name] = "".join(element_to_path(el) for el in root if el.tag.split("}")[-1] != "title")
        filled.append(name)
    if missing:
        sys.exit(f"icônes introuvables : {' '.join(missing)}")

    dest = Path(__file__).resolve().parent.parent / "components"
    lines = [
        ".pragma library",
        "",
        f"// Généré par tools/gen-icons.py depuis lucide-static {version} et simple-icons "
        f"{(brands / 'version').read_text().strip()}, ne pas modifier à la main.",
        "// Tracés Lucide, licence ISC (voir components/LUCIDE-LICENSE) ; logos simple-icons, CC0.",
        "",
        "var paths = {",
    ]
    lines += [f"    {json.dumps(k)}: {json.dumps(v)}," for k, v in sorted(out.items())]
    lines += ["};", "", "// Logos à remplir plutôt qu'à tracer", "var filled = {"]
    lines += [f"    {json.dumps(k)}: true," for k in filled]
    lines += ["};", ""]
    (dest / "icons.js").write_text("\n".join(lines))
    (dest / "LUCIDE-LICENSE").write_text((pkg / "LICENSE").read_text())
    print(f"{len(out)} icônes écrites dans {dest / 'icons.js'}")


if __name__ == "__main__":
    main()
