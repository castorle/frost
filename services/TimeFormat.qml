pragma Singleton

import QtQuick
import Quickshell
import qs.config

// Format de l'heure choisi dans Paramètres → Date, heure et météo (24 h ou 12 h, secondes) : barre,
// écran de verrouillage, météo heure par heure.
Singleton {
    readonly property bool h24: Config.state.clock24
    readonly property bool seconds: Config.state.clockSeconds

    function time(d: date, withSeconds: bool): string {
        const sec = withSeconds ? ":ss" : "";
        return Qt.formatTime(d, h24 ? `HH:mm${sec}` : `h:mm${sec} AP`);
    }
}
