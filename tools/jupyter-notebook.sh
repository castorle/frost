#!/bin/sh
# Jupyter Notebook depuis le lanceur : rouvre le serveur déjà lancé dans le navigateur,
# sinon en démarre un (dossier personnel) qui ouvre lui-même le navigateur.
# Journal du serveur : ~/.local/state/frost/jupyter.log
#
# Le jeton du serveur donne accès à un terminal sous ton compte : journal et page
# d'ouverture lisibles par toi seul (umask 077), et jamais de jeton dans une ligne de
# commande (visible de tous dans ps).
umask 077

if ! command -v jupyter >/dev/null 2>&1; then
    notify-send -a frost -i jupyter "Jupyter Notebook absent" "Installe-le : sudo pacman -S jupyter-notebook"
    exit 1
fi

url=$(jupyter server list --json 2>/dev/null | head -n 1 | jq -r 'select(.url) | "\(.url)tree?token=\(.token)"' 2>/dev/null)
if [ -n "$url" ]; then
    # Page locale qui redirige vers le serveur (comme le fait Jupyter lui-même) :
    # le navigateur reçoit un chemin de fichier, pas l'adresse avec le jeton
    page=${XDG_RUNTIME_DIR:-$HOME/.cache}/frost-jupyter.html
    printf '<!DOCTYPE html><meta http-equiv="refresh" content="0;url=%s"><title>Jupyter</title>\n' "$url" > "$page"
    exec xdg-open "$page"
fi

log=$HOME/.local/state/frost/jupyter.log
mkdir -p "$(dirname "$log")"
# Journal d'un ancien lancement (créé avant umask 077) : remis en privé
[ -e "$log" ] && chmod 600 "$log"
cd "$HOME" || exit 1
exec jupyter notebook >"$log" 2>&1
