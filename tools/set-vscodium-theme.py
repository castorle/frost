#!/usr/bin/env python3
"""Thème Frost dans les réglages de VSCodium (install.sh, étape Applis thémées).

settings.json est du JSON avec commentaires (JSONC) : les clés sont remplacées ou
ajoutées dans le texte, sans relire puis réécrire tout le fichier, pour que les
commentaires et la mise en forme restent. Le résultat est vérifié (JSONC valide, clés
présentes) avant d'être écrit ; sinon rien n'est modifié.

Usage : python3 -I tools/set-vscodium-theme.py <settings.json>
"""
import json
import os
import re
import sys

SETTINGS = {
    "workbench.colorTheme": "Frost",
    "workbench.preferredDarkColorTheme": "Frost",
    "workbench.preferredLightColorTheme": "Frost Clair",
    "window.autoDetectColorScheme": True,
}


def spans(text: str) -> tuple[list[tuple[int, int]], list[tuple[int, int]]]:
    """Positions des commentaires et des chaînes ([début, fin[)."""
    comments, strings = [], []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            strings.append((i, j + 1))
            i = j + 1
        elif text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            comments.append((i, j))
            i = j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            comments.append((i, j))
            i = j
        else:
            i += 1
    return comments, strings


def inside(pos: int, ranges: list[tuple[int, int]]) -> bool:
    return any(a <= pos < b for a, b in ranges)


def strip(text: str) -> str:
    """JSONC → JSON : commentaires et virgules finales retirés (hors chaînes)."""
    comments, _ = spans(text)
    out, last = [], 0
    for a, b in comments:
        out.append(text[last:a])
        last = b
    out.append(text[last:])
    plain = "".join(out)
    _, strings = spans(plain)
    res, i = [], 0
    while i < len(plain):
        m = re.match(r",(\s*[}\]])", plain[i:])
        if m and not inside(i, strings):
            res.append(m.group(1))
            i += m.end()
        else:
            res.append(plain[i])
            i += 1
    return "".join(res)


def edit(text: str) -> str:
    if text.strip() == "":
        text = "{\n}\n"
    for key, value in SETTINGS.items():
        comments, strings = spans(text)
        literal = json.dumps(value, ensure_ascii=False)
        pat = re.compile(r'"%s"\s*:\s*("(?:[^"\\]|\\.)*"|true|false|null|-?\d[\d.eE+-]*)' % re.escape(key))
        # Vraie clé : début d'une chaîne du texte, hors commentaire
        starts = {a for a, _ in strings}
        hit = next((m for m in pat.finditer(text) if m.start() in starts and not inside(m.start(), comments)), None)
        if hit:
            text = text[:hit.start(1)] + literal + text[hit.end(1):]
            continue
        # Absente : ajoutée en tête de l'objet principal
        brace = next(i for i, ch in enumerate(text) if ch == "{" and not inside(i, comments))
        rest = strip(text[brace + 1:]).lstrip()
        tail = "\n" if rest.startswith("}") else ","
        text = f'{text[:brace + 1]}\n    "{key}": {literal}{tail}{text[brace + 1:]}'
    return text


def main() -> int:
    path = sys.argv[1]
    old = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
    try:
        new = edit(old)
        data = json.loads(strip(new))
        if not isinstance(data, dict) or any(data.get(k) != v for k, v in SETTINGS.items()):
            raise ValueError("clés absentes après modification")
    except (ValueError, StopIteration) as err:
        print(f"   VSCodium : settings.json non modifié ({err}) ; choisis le thème Frost dans VSCodium (Ctrl + K, Ctrl + T)")
        return 1
    if new != old:
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(new if new.endswith("\n") else new + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
