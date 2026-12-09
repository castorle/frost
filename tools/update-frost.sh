#!/bin/sh
# Met à jour frost depuis son dépôt git (avance rapide seulement : jamais de fusion, et
# rien n'est fait s'il y a des modifications locales). Quickshell se recharge tout seul
# quand ses fichiers changent ; Hyprland est rechargé si sa config a changé.
# Lancé par le panneau Mises à jour et la commande du lanceur ; utilisable à la main.

cd "$(dirname "$0")/.." || exit 1
export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

notify() {
    printf '%s\n%s\n' "$2" "$3"
    notify-send -a frost -i "$1" "$2" "$3" 2>/dev/null
}

# config/shared.json (réglages partagés, réécrit par le shell) ne compte pas : il est mis
# de côté pendant la mise à jour, puis remis, sauf si l'autre machine l'a changé
SHARED=config/shared.json
if [ -n "$(git status --porcelain --untracked-files=no -- . ":(exclude)$SHARED")" ]; then
    notify dialog-warning "Mise à jour du rice impossible" "Modifications locales non commitées dans ${PWD#"$HOME"/} : commite-les ou mets-les de côté."
    exit 1
fi

stashed=0
if ! git diff --quiet -- "$SHARED"; then
    git stash push -q -m "frost : réglages partagés" -- "$SHARED" && stashed=1
fi

before=$(git rev-parse HEAD)
if ! out=$(git pull -q --ff-only 2>&1); then
    [ "$stashed" = 1 ] && git stash pop -q
    notify dialog-error "Mise à jour du rice impossible" "$(printf '%s' "$out" | tail -n 3)"
    exit 1
fi

shared_note=""
if [ "$stashed" = 1 ]; then
    if git diff --quiet "$before" HEAD -- "$SHARED"; then
        git stash pop -q
    else
        # Reçus de l'autre machine : ils remplacent les réglages locaux non poussés
        git stash drop -q
        shared_note="Réglages partagés reçus de l'autre machine (les modifications locales non poussées sont remplacées)."
    fi
fi

n=$(git rev-list --count "$before"..HEAD)
if [ "$n" = 0 ]; then
    notify system-software-update "Rice déjà à jour" ""
    exit 0
fi

changed=$(git diff --name-only "$before" HEAD)
printf '%s\n' "$changed" | grep -q '^hypr/' && hyprctl reload >/dev/null 2>&1

msg="$n commit$([ "$n" -gt 1 ] && echo s) : $(git log -1 --format=%s)"
printf '%s\n' "$changed" | grep -qx 'install.sh' && msg="$msg
L'installeur a changé : relance install.sh si besoin."
[ -n "$shared_note" ] && msg="$msg
$shared_note"

# Laisse Quickshell se recharger (il affiche les notifications) avant de prévenir
sleep 2
notify system-software-update "Rice mis à jour" "$msg"
