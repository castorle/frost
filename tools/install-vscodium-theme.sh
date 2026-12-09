#!/bin/sh
# Installe dans VSCodium l'extension de thème « Frost » (apps/vscodium), puis laisse
# matugen (services/Appearance.qml) écrire les couleurs dans son fichier de thème.
# À relancer seulement si l'extension a été désinstallée.
set -e
src=$(dirname "$0")/../apps/vscodium
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/extension/themes"
cp "$src/extension.vsixmanifest" "$src/[Content_Types].xml" "$tmp/"
cp "$src/package.json" "$tmp/extension/"
cp "$src/themes/frost-color-theme.json" "$tmp/extension/themes/"
# Archive .vsix (zip) avec le module zipfile de Python : zip n'est pas forcément installé
(cd "$tmp" && python3 -I -c '
import pathlib, zipfile
with zipfile.ZipFile("frost-theme.vsix", "w", zipfile.ZIP_DEFLATED) as z:
    for f in ["extension.vsixmanifest", "[Content_Types].xml", *map(str, pathlib.Path("extension").rglob("*"))]:
        z.write(f)
')
codium --install-extension "$tmp/frost-theme.vsix" --force
