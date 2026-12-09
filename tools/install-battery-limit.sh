#!/bin/sh
# Limite de charge de la batterie réglable depuis frost (Paramètres → Machine et synchro), sans
# sudo à chaque fois : règle udev qui donne au groupe de l'utilisateur le droit d'écrire
# - charge_control_end_threshold (seuil du noyau, la plupart des portables), ou à défaut
# - conservation_mode (Lenovo IdeaPad, pilote ideapad_acpi : charge arrêtée vers 80 %).
# À lancer une fois en tant qu'utilisateur (sudo demandé).
# Retour arrière : sudo rm /etc/udev/rules.d/90-frost-battery.rules
set -e
rule=/etc/udev/rules.d/90-frost-battery.rules

# wheel si l'utilisateur en fait partie (cas habituel sur Arch), sinon son groupe principal
group=$(id -gn)
id -nG | tr ' ' '\n' | grep -qx wheel && group=wheel

if ls /sys/class/power_supply/BAT*/charge_control_end_threshold >/dev/null 2>&1; then
    sudo tee "$rule" >/dev/null <<EOF
# frost : limite de charge modifiable par le groupe $group (tools/install-battery-limit.sh)
SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="/bin/chgrp $group /sys%p/charge_control_end_threshold", RUN+="/bin/chmod g+w /sys%p/charge_control_end_threshold"
EOF
    sudo udevadm control --reload
    sudo udevadm trigger --subsystem-match=power_supply --action=add
elif dev=$(ls -d /sys/bus/platform/drivers/ideapad_acpi/*/ 2>/dev/null | while read -r d; do [ -f "$d/conservation_mode" ] && { printf '%s' "${d%/}"; break; }; done) && [ -n "$dev" ]; then
    sudo tee "$rule" >/dev/null <<EOF
# frost : mode conservation (IdeaPad) modifiable par le groupe $group (tools/install-battery-limit.sh)
SUBSYSTEM=="platform", DRIVER=="ideapad_acpi", RUN+="/bin/chgrp $group /sys%p/conservation_mode", RUN+="/bin/chmod g+w /sys%p/conservation_mode"
EOF
    sudo udevadm control --reload
    # Seulement ce périphérique (« change » : ne relance pas les autres règles d'ajout)
    sudo udevadm trigger --action=change "$(readlink -f "$dev")"
else
    echo "Cette batterie ne propose pas de limite de charge (ni charge_control_end_threshold, ni mode conservation ideapad_acpi)."
    exit 1
fi
echo "Limite de charge réglable dans Paramètres → Machine et synchro."
