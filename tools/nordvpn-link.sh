#!/bin/sh
# Lien nordvpn:// ouvert par le navigateur (bouton « Continue » après la connexion au
# compte NordVPN) : `nordvpn click` le traite sans terminal (connexion, création de
# compte, achat), puis frost relit le compte. Déclaré par tools/install-nordvpn-link.sh.
url=$1
case $url in
nordvpn://* | NORDVPN://*) ;;
*) exit 1 ;;
esac

# Entrée vide : `click` n'attend pas qu'on appuie sur Entrée
out=$(timeout -s INT -k 5 30 nordvpn click "$url" </dev/null 2>&1)

if printf '%s' "$out" | grep -q 'Welcome to NordVPN'; then
    # frost l'annonce lui-même ; sinon (session Plasma…), une notification
    qs -c frost ipc call vpn refresh >/dev/null 2>&1 ||
        notify-send -a NordVPN -i nordvpn "NordVPN" "Compte connecté."
else
    fallback="La connexion au compte n'a pas abouti."
    msg=$(printf '%s\n' "$out" | grep -v -e '^[[:space:]]*$' -e "Press 'Enter'" -e 'To use nordvpn' | head -n 3)
    notify-send -a NordVPN -i dialog-warning "Connexion à NordVPN" "${msg:-$fallback}"
    qs -c frost ipc call vpn refresh >/dev/null 2>&1 || true
fi
