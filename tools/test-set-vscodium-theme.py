#!/usr/bin/env python3
"""Tests de tools/set-vscodium-theme.py : JSONC avec commentaires, virgules finales,
clés en commentaire, fichier absent, vide ou cassé (jamais modifié).
Usage : python3 -I tools/test-set-vscodium-theme.py (lancé par la CI)."""
import importlib.util
import json
import pathlib
import sys
import tempfile

here = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("sv", here / "set-vscodium-theme.py")
sv = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sv)

fails = 0


def check(name, ok, detail=""):
    global fails
    fails += not ok
    print(("ok   " if ok else "ÉCHEC"), name, "" if ok else f"\n   {detail}")


def run(content):
    with tempfile.TemporaryDirectory() as d:
        p = pathlib.Path(d) / "settings.json"
        if content is not None:
            p.write_text(content)
        sys.argv = ["x", str(p)]
        code = sv.main()
        return code, p.read_text() if p.exists() else None


def themed(text):
    data = json.loads(sv.strip(text))
    return all(data.get(k) == v for k, v in sv.SETTINGS.items()), data


for name, content in [("absent", None), ("vide", ""), ("objet vide", "{}\n")]:
    code, out = run(content)
    check(f"{name} : thème ajouté", code == 0 and themed(out)[0], out)

src = """// Mes réglages
{
    // police
    "editor.fontSize": 14, /* bloc */
    // "workbench.colorTheme": "Ancien en commentaire",
    "workbench.colorTheme": "Default Dark+",
    "url": "http://exemple//pas un commentaire",
}
"""
code, out = run(src)
ok, data = themed(out)
check("JSONC : thème appliqué", code == 0 and ok, out)
check("JSONC : commentaires gardés", "// Mes réglages" in out and "/* bloc */" in out and "// police" in out, out)
check("JSONC : clé en commentaire intacte", '// "workbench.colorTheme": "Ancien en commentaire"' in out, out)
check("JSONC : « // » dans une chaîne intact", data.get("url") == "http://exemple//pas un commentaire", out)
check("JSONC : autres réglages gardés", data.get("editor.fontSize") == 14, out)

code, out = run('{ "workbench.colorTheme": "Th\\"eme", "window.autoDetectColorScheme": false }')
check("guillemet échappé dans l'ancienne valeur", code == 0 and themed(out)[0], out)

code, out = run('{ "a": ')
check("fichier cassé : non modifié", code == 1 and out == '{ "a": ', out)

code, out = run(json.dumps({**sv.SETTINGS}, indent=4) + "\n")
check("déjà en place : inchangé", code == 0 and out == json.dumps({**sv.SETTINGS}, indent=4) + "\n", out)

sys.exit(1 if fails else 0)
