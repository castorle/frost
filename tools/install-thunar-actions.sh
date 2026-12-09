#!/bin/sh
# Ajoute au clic droit de Thunar les menus « Convertir l'image / le son / la vidéo »
# (tools/convert.sh). Les actions frost (unique-id « frost-… ») sont remplacées à
# chaque passage ; les actions créées à la main dans Thunar sont gardées.
# Thunar relit uca.xml au démarrage : le quitter (thunar -q) pour voir les menus.
dest=$(cd "$(dirname "$0")/.." && pwd)
python3 -I - "$HOME/.config/Thunar/uca.xml" "$dest/tools/convert.sh" <<'PY'
import os, sys
import xml.etree.ElementTree as ET

uca, script = sys.argv[1], sys.argv[2]

IMG, SON, VID = "Convertir l'image", "Convertir le son", "Convertir la vidéo"
actions = [
    # (id, sous-menu, nom, cible, icône, type de fichiers)
    ("img-png", IMG, "En PNG", "png", "image-x-generic", "image-files"),
    ("img-jpg", IMG, "En JPG", "jpg", "image-x-generic", "image-files"),
    ("img-webp", IMG, "En WebP", "webp", "image-x-generic", "image-files"),
    ("img-avif", IMG, "En AVIF", "avif", "image-x-generic", "image-files"),
    ("img-moitie", IMG, "Réduire de moitié", "image-moitie", "transform-scale", "image-files"),
    ("son-mp3", SON, "En MP3", "mp3", "audio-x-generic", "audio-files"),
    ("son-flac", SON, "En FLAC (sans perte)", "flac", "audio-x-generic", "audio-files"),
    ("son-opus", SON, "En Opus", "opus", "audio-x-generic", "audio-files"),
    ("son-wav", SON, "En WAV", "wav", "audio-x-generic", "audio-files"),
    ("vid-mp4", VID, "En MP4", "mp4", "video-x-generic", "video-files"),
    ("vid-webm", VID, "En WebM", "webm", "video-x-generic", "video-files"),
    ("vid-mkv", VID, "En MKV (sans réencodage)", "mkv", "video-x-generic", "video-files"),
    ("vid-compressee", VID, "Compresser (plus léger)", "video-compressee", "package-x-generic", "video-files"),
    ("vid-720p", VID, "Réduire en 720p", "video-720p", "transform-scale", "video-files"),
    ("vid-gif", VID, "En GIF animé", "gif", "image-gif", "video-files"),
    ("vid-son", VID, "Extraire le son (MP3)", "video-son", "audio-x-generic", "video-files"),
]

if os.path.exists(uca):
    root = ET.parse(uca).getroot()
else:
    root = ET.Element("actions")

for a in list(root.findall("action")):
    if (a.findtext("unique-id") or "").startswith("frost-"):
        root.remove(a)

for uid, sub, name, cible, icon, kind in actions:
    a = ET.SubElement(root, "action")
    for tag, text in (("icon", icon), ("name", name), ("submenu", sub),
                      ("unique-id", "frost-convert-" + uid),
                      ("command", f"sh '{script}' {cible} %F"),
                      ("description", f"{sub} : {name.lower()} (copie à côté de l'original)"),
                      ("range", ""), ("patterns", "*")):
        ET.SubElement(a, tag).text = text
    ET.SubElement(a, kind)

ET.indent(root, space="\t")
os.makedirs(os.path.dirname(uca), exist_ok=True)
with open(uca, "w", encoding="utf-8") as fh:
    fh.write('<?xml version="1.0" encoding="UTF-8"?>\n')
    fh.write(ET.tostring(root, encoding="unicode") + "\n")
print(f"   actions « Convertir » posées dans {uca.replace(os.path.expanduser('~'), '~')}")
PY
