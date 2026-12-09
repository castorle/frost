#!/usr/bin/env python3
"""Génère services/vpn-countries.js : nom français et code ISO (drapeau) des pays des
serveurs NordVPN, pour services/Vpn.qml.

La commande `nordvpn` donne les pays en anglais (« United_States »). La table est faite
une fois, depuis la liste publique de Nord et les traductions du paquet iso-codes :

    curl -sSfLo /tmp/countries.json https://api.nordvpn.com/v1/servers/countries
    python3 -I tools/gen-vpn-countries.py /tmp/countries.json

Les noms sont indexés sans majuscules ni ponctuation (« unitedstates ») : c'est aussi ce
que fait services/Vpn.qml pour les retrouver. Un pays absent garde son nom anglais.
"""

import gettext
import json
import re
import sys
from pathlib import Path

ISO = Path("/usr/share/iso-codes/json/iso_3166-1.json")

# Noms ISO trop formels ou absents d'iso-codes
OVERRIDES = {
    "BO": "Bolivie",
    "BN": "Brunei",
    "CZ": "Tchéquie",
    "GB": "Royaume-Uni",
    "GL": "Groenland",
    "IR": "Iran",
    "KR": "Corée du Sud",
    "LA": "Laos",
    "MD": "Moldavie",
    "MK": "Macédoine du Nord",
    "RU": "Russie",
    "SY": "Syrie",
    "TW": "Taïwan",
    "TZ": "Tanzanie",
    "US": "États-Unis",
    "VE": "Venezuela",
    "VN": "Viêt Nam",
    "XK": "Kosovo",
}


def key(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def main():
    countries = json.loads(Path(sys.argv[1]).read_text())
    iso = {c["alpha_2"]: c for c in json.loads(ISO.read_text())["3166-1"]}
    fr = gettext.translation("iso_3166-1", localedir="/usr/share/locale", languages=["fr"])

    out = {}
    for c in countries:
        code = c["code"].upper()
        name = OVERRIDES.get(code)
        entry = iso.get(code)
        if name is None and entry is not None:
            for field in ("common_name", "name"):
                if field in entry and fr.gettext(entry[field]) != entry[field]:
                    name = fr.gettext(entry[field])
                    break
        out[key(c["name"])] = [code, name or c["name"]]

    lines = [
        ".pragma library",
        "",
        "// Généré par tools/gen-vpn-countries.py (liste publique des pays de NordVPN, noms",
        "// français d'iso-codes), ne pas modifier à la main.",
        "// Clé : nom anglais de `nordvpn countries` sans majuscules ni ponctuation.",
        "",
        "var countries = {",
    ]
    lines += [f"    {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}," for k, v in sorted(out.items())]
    lines += ["};", ""]
    dest = Path(__file__).resolve().parent.parent / "services" / "vpn-countries.js"
    dest.write_text("\n".join(lines))
    print(f"{len(out)} pays écrits dans {dest}")


if __name__ == "__main__":
    main()
