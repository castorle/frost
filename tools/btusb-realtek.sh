#!/bin/sh
# frost : pilote Bluetooth corrigé pour la puce Realtek 13d3:3558 (RTL8821CE).
# Le btusb du noyau ne la range pas parmi les puces Realtek : son firmware n'est jamais chargé
# et le son Bluetooth décroche (casque connecté mais muet, « link tx timeout »). Corrigé en
# amont (commit ac043b566ac3), pas encore dans tous les noyaux CachyOS.
#
# Pour chaque noyau installé qui n'a pas le correctif : télécharge les sources de btusb de sa
# version (git.kernel.org), ajoute la ligne qui manque, compile, et installe le module dans
# /usr/lib/modules/<version>/updates/ (prioritaire sur celui d'origine). La copie est retirée
# dès que le noyau reconnaît la puce, ou quand ce noyau est désinstallé.
#
# Installé dans /usr/local/lib/frost/ par tools/install-btusb-realtek.sh, et lancé par le
# hook pacman 80-frost-btusb-realtek.hook à chaque installation ou mise à jour d'un noyau.
#
#   btusb-realtek.sh                             tous les noyaux installés (root)
#   btusb-realtek.sh --check                     quels noyaux ont besoin du correctif (0 : au moins un)
#   btusb-realtek.sh --test <version> <dossier>  compile seulement, dans <dossier>/btusb.ko
set -u

MODULES=/usr/lib/modules
SRC=https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/drivers/bluetooth
# Ligne du correctif amont, ajoutée sous « Realtek 8821CE Bluetooth devices »
ENTRY='	{ USB_DEVICE(0x13d3, 0x3558), .driver_info = BTUSB_REALTEK |
						     BTUSB_WIDEBAND_SPEECH },'

say() { printf 'btusb 13d3:3558 : %s\n' "$*"; }

# has_id <module> : 0 si sa table d'appareils contient 13d3:3558 (struct usb_device_id :
# match_flags = 3 (vendeur + produit), idVendor, idProduct, en petit-boutiste)
has_id() {
    case $1 in
        *.zst) zstd -dcq -- "$1" ;;
        *.xz) xz -dcq -- "$1" ;;
        *.gz) gzip -dcq -- "$1" ;;
        *) cat -- "$1" ;;
    esac | python3 -Ic 'import sys; sys.exit(bytes.fromhex("0300d3135835") not in sys.stdin.buffer.read())'
}

# Module btusb d'origine du noyau (rien s'il est intégré au noyau ou absent)
stock_of() {
    for f in "$MODULES/$1"/kernel/drivers/bluetooth/btusb.ko*; do
        [ -f "$f" ] && { printf '%s' "$f"; return; }
    done
}

# 0 si ce noyau est installé et que son btusb ne connaît pas la puce
needs_fix() {
    [ -f "$MODULES/$1/vmlinuz" ] || return 1
    stock=$(stock_of "$1")
    [ -n "$stock" ] && ! has_id "$stock"
}

# Étiquette git : 7.3.6-3-cachyos → v7.3.6, 7.4.0-1-cachyos → v7.4, 7.4.0-rc3-… → v7.4-rc3
tag_of() {
    base=${1%%-*}
    case $base in *.*.0) base=${base%.0} ;; esac
    rc=$(printf '%s' "$1" | sed -n 's/^[^-]*-\(rc[0-9][0-9]*\).*/\1/p')
    printf 'v%s%s' "$base" "${rc:+-$rc}"
}

fetch() { curl -fsSL --retry 2 --max-time 60 -o "$3/$1" "$SRC/$1?h=$2"; }

# build_in <version> <dossier de travail> : sources, correctif, compilation
build_in() {
    ver=$1 w=$2 kdir=$MODULES/$1/build tag=$(tag_of "$1")
    # Source principale : btusb_main.c depuis la 7.x, btusb.c avant (d'où l'erreur tue)
    if fetch btusb_main.c "$tag" "$w" 2>/dev/null; then
        main=btusb_main
    elif fetch btusb.c "$tag" "$w"; then
        main=btusb
    else
        say "$ver : sources $tag introuvables sur git.kernel.org (réseau ?)"
        return 1
    fi
    if ! fetch Makefile "$tag" "$w"; then
        say "$ver : Makefile $tag introuvable"
        return 1
    fi
    mv "$w/Makefile" "$w/Makefile.amont"
    # Le module doit être fait de ce seul fichier : sinon le Makefile amont a changé, on ne devine pas
    if grep -E '^btusb-' "$w/Makefile.amont" | grep -qvE "^btusb-y[[:space:]]*:=[[:space:]]*$main\.o[[:space:]]*\$"; then
        say "$ver : btusb est fait de plusieurs fichiers dans $tag, non pris en charge"
        return 1
    fi
    for h in $(sed -n 's/^#include "\([A-Za-z0-9_]*\.h\)".*/\1/p' "$w/$main.c"); do
        fetch "$h" "$tag" "$w" || { say "$ver : $h introuvable dans $tag"; return 1; }
    done

    if ! grep -q 'USB_DEVICE(0x13d3, 0x3558)' "$w/$main.c"; then
        ENTRY=$ENTRY awk '{ print } !done && /\/\* Realtek 8821CE Bluetooth devices \*\// { print ENVIRON["ENTRY"]; done = 1 }' \
            "$w/$main.c" >"$w/patched.c"
        grep -q 'USB_DEVICE(0x13d3, 0x3558)' "$w/patched.c" ||
            { say "$ver : liste « Realtek 8821CE » introuvable dans $main.c ($tag)"; return 1; }
        mv "$w/patched.c" "$w/$main.c"
    fi

    {
        echo 'obj-m += btusb.o'
        [ "$main" = btusb_main ] && echo 'btusb-y := btusb_main.o'
        grep -E '^CONTEXT_ANALYSIS[[:space:]]*:?=' "$w/Makefile.amont"
    } >"$w/Kbuild"

    # Noyaux CachyOS compilés avec clang : le module doit l'être aussi
    llvm=""
    grep -q '^CONFIG_CC_IS_CLANG=y' "$kdir/.config" 2>/dev/null && llvm=LLVM=1
    # shellcheck disable=SC2086 # $llvm : vide ou LLVM=1
    if ! make -C "$kdir" M="$w" $llvm -j"$(nproc)" modules >"$w/build.log" 2>&1; then
        say "$ver : échec de la compilation"
        tail -n 15 "$w/build.log"
        return 1
    fi
    if [ "$(modinfo -F vermagic "$w/btusb.ko" | cut -d' ' -f1)" != "$ver" ] || ! has_id "$w/btusb.ko"; then
        say "$ver : module compilé inattendu (version ou table d'appareils)"
        return 1
    fi
}

# build <version> <fichier> : compile le btusb corrigé de ce noyau et l'installe en <fichier>
build() {
    if [ ! -f "$MODULES/$1/build/Makefile" ]; then
        say "$1 : en-têtes du noyau absents (paquet …-headers), rien de compilé"
        return 1
    fi
    work=$(mktemp -d) || return 1
    build_in "$1" "$work" && install -Dm644 "$work/btusb.ko" "$2"
    rc=$?
    rm -rf "$work"
    return $rc
}

case ${1:-} in
    --check)
        n=0
        for d in "$MODULES"/*/; do
            v=$(basename "$d")
            needs_fix "$v" || continue
            n=$((n + 1))
            if [ -f "${d}updates/btusb.ko" ] && has_id "${d}updates/btusb.ko"; then
                say "$v : correctif nécessaire, pilote corrigé en place"
            else
                say "$v : correctif nécessaire, pas encore installé"
            fi
        done
        [ $n -gt 0 ] || say "tous les noyaux installés reconnaissent la puce"
        [ $n -gt 0 ]
        exit
        ;;
    --test)
        [ $# = 3 ] || { echo "usage : $0 --test <version> <dossier>"; exit 2; }
        build "$2" "$3/btusb.ko" && say "$2 : compilé dans $3/btusb.ko"
        exit
        ;;
    "") ;;
    *)
        sed -n '2,17p' "$0"
        exit 2
        ;;
esac

[ "$(id -u)" = 0 ] || { echo "À lancer en root (c'est le hook pacman qui s'en charge)."; exit 1; }

status=0
for d in "$MODULES"/*/; do
    v=$(basename "$d")
    ko=$MODULES/$v/updates/btusb.ko
    if [ ! -f "$MODULES/$v/vmlinuz" ]; then
        # Noyau désinstallé : la copie restée derrière (pacman ne la connaît pas) est retirée
        if [ -f "$ko" ]; then
            rm -f "$ko"
            rmdir "$MODULES/$v/updates" "$MODULES/$v" 2>/dev/null
            say "$v : noyau retiré, pilote corrigé supprimé"
        fi
        continue
    fi
    if ! needs_fix "$v"; then
        if [ -f "$ko" ] && has_id "$ko"; then
            rm -f "$ko"
            rmdir "$MODULES/$v/updates" 2>/dev/null
            depmod -a "$v"
            say "$v : le noyau reconnaît la puce, pilote corrigé retiré"
        fi
        continue
    fi
    if [ -f "$ko" ] && has_id "$ko" && [ "$(modinfo -F vermagic "$ko" | cut -d' ' -f1)" = "$v" ]; then
        say "$v : pilote corrigé déjà en place"
        continue
    fi
    if build "$v" "$ko"; then
        depmod -a "$v"
        say "$v : pilote corrigé installé"
    else
        status=1
    fi
done
exit $status
