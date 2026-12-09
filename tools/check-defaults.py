#!/usr/bin/env python3
"""Vérifie que les valeurs par défaut des réglages concordent entre :
- config/Config.qml (JsonAdapter de state.json : la référence) ;
- services/Design.qml (Design.defaults, utilisées par « Réinitialiser » et la synchro) ;
- hypr/*.lua (replis num/bool/str lus avant le démarrage du shell).

Usage : python3 -I tools/check-defaults.py [dossier du dépôt]. Code de sortie 1 en cas d'écart.
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent)


def norm(v: str) -> str:
    v = v.strip().rstrip(",").strip()
    if len(v) >= 2 and v[0] == v[-1] == '"':
        return v[1:-1]
    try:
        f = float(v)
        return repr(int(f)) if f == int(f) else repr(f)
    except ValueError:
        return v


config = {}
for m in re.finditer(r"^\s*property (?:bool|int|real|string) (\w+): ([^\n]+)$", (root / "config/Config.qml").read_text(), re.M):
    config[m.group(1)] = norm(m.group(2))

errors = []

design = (root / "services/Design.qml").read_text()
block = re.search(r"defaults: \(\{(.*?)\}\)", design, re.S)
if not block:
    errors.append("services/Design.qml : bloc « defaults » introuvable")
else:
    for m in re.finditer(r"^\s*(\w+): ([^\n]+?),?$", block.group(1), re.M):
        k, v = m.group(1), norm(m.group(2))
        if k not in config:
            errors.append(f"Design.defaults.{k} : absent de Config.qml")
        elif config[k] != v:
            errors.append(f"Design.defaults.{k} = {v}, Config.qml = {config[k]}")

checked = 0
for lua in sorted((root / "hypr").glob("*.lua")):
    for m in re.finditer(r'\b(?:num|bool|str)\("(\w+)",\s*([^)]+)\)', lua.read_text()):
        k, v = m.group(1), norm(m.group(2))
        checked += 1
        if k not in config:
            errors.append(f"{lua.relative_to(root)} : {k} absent de Config.qml")
        elif config[k] != v:
            errors.append(f"{lua.relative_to(root)} : {k} = {v}, Config.qml = {config[k]}")

for e in errors:
    print(f"écart : {e}")
print(f"{checked} replis Lua et {len(config)} réglages vérifiés, {len(errors)} écart(s)")
sys.exit(1 if errors else 0)
