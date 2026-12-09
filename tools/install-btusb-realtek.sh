#!/bin/sh
# Puce Bluetooth Realtek 13d3:3558 (RTL8821CE) : le noyau ne la reconnaît pas, son firmware
# n'est jamais chargé et le son Bluetooth décroche (casque connecté mais muet). Installe un
# btusb corrigé pour chaque noyau (voir btusb-realtek.sh), recompilé par un hook pacman à
# chaque installation ou mise à jour d'un noyau, et retiré tout seul quand le noyau aura le
# correctif. Le script lancé en root est copié hors du dossier personnel.
# À lancer une fois en tant qu'utilisateur (sudo demandé).
# Retour arrière : sudo rm /etc/pacman.d/hooks/80-frost-btusb-realtek.hook /usr/local/lib/frost/btusb-realtek.sh /usr/lib/modules/*/updates/btusb.ko; sudo depmod -a
set -e
here=$(dirname "$0")
LIB=/usr/local/lib/frost/btusb-realtek.sh
HOOK=/etc/pacman.d/hooks/80-frost-btusb-realtek.hook

found=0
for d in /sys/bus/usb/devices/*; do
    if [ "$(cat "$d/idVendor" 2>/dev/null):$(cat "$d/idProduct" 2>/dev/null)" = 13d3:3558 ]; then
        found=1
    fi
done
if [ $found = 0 ]; then
    echo "Pas de puce Bluetooth Realtek 13d3:3558 sur ce PC : rien à faire."
    exit 1
fi
if ! sh "$here/btusb-realtek.sh" --check; then
    echo "   rien à faire : le noyau reconnaît déjà la puce"
    exit 0
fi

# Pour compiler : les en-têtes de chaque noyau installé (ils amènent clang, lld, llvm) et make
need=""
for k in /usr/lib/modules/*/vmlinuz; do
    [ -f "$k" ] || continue
    pkg=$(pacman -Qqo "$k" 2>/dev/null) || continue
    pacman -Qq "$pkg-headers" >/dev/null 2>&1 && continue
    if pacman -Si "$pkg-headers" >/dev/null 2>&1; then
        need="$need $pkg-headers"
    else
        echo "   $pkg : pas de paquet $pkg-headers, ce noyau garde son pilote d'origine"
    fi
done
command -v make >/dev/null || need="$need make"
if [ -n "$need" ]; then
    echo "   à installer pour compiler le pilote :$need"
    # shellcheck disable=SC2086 # liste de paquets
    sudo pacman -S --needed $need
fi

sudo install -Dm755 "$here/btusb-realtek.sh" "$LIB"
sudo mkdir -p "$(dirname "$HOOK")"
sudo tee "$HOOK" >/dev/null <<EOF
# frost (tools/install-btusb-realtek.sh) : btusb corrigé pour la puce Bluetooth Realtek
# 13d3:3558, recompilé pour chaque noyau installé ou mis à jour (après depmod, avant l'initramfs)
[Trigger]
Operation = Install
Operation = Upgrade
Operation = Remove
Type = Path
Target = usr/lib/modules/*/vmlinuz
Target = usr/lib/modules/*/build/Makefile

[Action]
Description = frost : pilote Bluetooth corrigé (Realtek 13d3:3558)...
When = PostTransaction
Exec = $LIB
EOF
echo "   hook pacman : $HOOK"

sudo "$LIB" || echo "   un noyau n'a pas pu être traité (voir au-dessus) : il garde son pilote d'origine"

# Noyau en cours : le pilote corrigé remplace tout de suite celui chargé
ko=/usr/lib/modules/$(uname -r)/updates/btusb.ko
if [ -f "$ko" ] && [ "$(cat /sys/module/btusb/srcversion 2>/dev/null)" != "$(modinfo -F srcversion "$ko")" ]; then
    echo "   rechargement du pilote Bluetooth (les appareils se reconnectent)"
    sudo modprobe -r btusb
    sudo modprobe btusb
fi
echo "Bluetooth Realtek : pilote corrigé, refait tout seul à chaque mise à jour du noyau."
