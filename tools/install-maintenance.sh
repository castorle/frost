#!/bin/sh
# Entretien automatique du système (sudo, une fois) :
# - cache pacman vidé chaque semaine par paccache.timer (pacman-contrib) : 2 versions
#   gardées par paquet (retour en arrière possible), paquets désinstallés retirés ;
# - instantanés snapper (/.snapshots) exclus de l'index plocate : sinon updatedb
#   réindexe chaque nuit une copie du système par instantané (index de plusieurs
#   centaines de Mo, plus d'une minute de disque).
# Relançable : ne change que ce qui manque.
set -e

if command -v paccache >/dev/null; then
    dropin=/etc/systemd/system/paccache.service.d/frost.conf
    sudo mkdir -p "$(dirname "$dropin")"
    printf '%s\n' '# frost (tools/install-maintenance.sh) : 2 versions gardées, désinstallés retirés' \
        '[Service]' 'ExecStart=' \
        'ExecStart=/usr/bin/paccache -rk2' \
        'ExecStart=/usr/bin/paccache -ruk0' | sudo tee "$dropin" >/dev/null
    sudo systemctl daemon-reload
    sudo systemctl enable --now paccache.timer
    echo "   cache pacman : nettoyage chaque semaine (paccache.timer)"
fi

conf=/etc/updatedb.conf
if [ -d /.snapshots ] && [ -f "$conf" ] && ! grep -q '^PRUNENAMES.*\.snapshots' "$conf"; then
    sudo sed -i -E 's/^(PRUNENAMES = ")/\1.snapshots /' "$conf"
    echo "   plocate : /.snapshots exclu de l'index (reconstruit à la prochaine passe)"
fi
