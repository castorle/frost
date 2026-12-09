#!/bin/sh
# Synchro horaire des emplois du temps (Paramètres → Emplois du temps) : timer systemd
# utilisateur frost-calendar.timer qui lance tools/sync-calendar.py. Installé tout seul
# par le shell au premier agenda ajouté ; relançable.
set -e

here=$(cd "$(dirname "$0")" && pwd)
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
mkdir -p "$units"

cat >"$units/frost-calendar.service" <<EOF
# frost (tools/install-calendar.sh)
[Unit]
Description=frost : synchronisation des emplois du temps
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 -I $here/sync-calendar.py
EOF

cat >"$units/frost-calendar.timer" <<EOF
# frost (tools/install-calendar.sh)
[Unit]
Description=frost : emplois du temps toutes les heures

[Timer]
OnStartupSec=1min
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now frost-calendar.timer
