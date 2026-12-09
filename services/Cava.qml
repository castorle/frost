pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Visualiseur audio (cava, sortie brute) : niveaux de 0 à 1 par bande, tant qu'un lecteur
// joue (et hors mode jeu). Sans cava, `ok` reste faux : la barre garde son animation.
Singleton {
    id: root

    property var values: []
    property bool ok: false
    // Seulement quand l'égaliseur se voit : pilule média affichée, au moins une barre
    // visible (masquée par une fenêtre plein écran), pas en jeu
    readonly property bool wanted: Media.playing && !GameMode.active && Config.state.showMedia && !Quickshell.screens.every(s => Surface.fullscreenOn(s))

    // Moyenne des bandes [from, to[ (graves à gauche)
    function level(from: int, to: int): real {
        const v = values.slice(from, to);
        return v.length > 0 ? v.reduce((a, b) => a + b, 0) / v.length : 0;
    }

    Process {
        running: root.wanted
        // cava laissé par un shell tué (SIGKILL) : arrêté avant d'en relancer un
        command: ["sh", "-c", "pkill -f \"^(/usr/bin/)?cava -p $1\"; exec cava -p \"$1\"", "sh", Quickshell.shellPath("config/cava.conf")]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(";").filter(s => s !== "").map(s => parseInt(s) / 100);
                if (v.length > 0) {
                    root.values = v;
                    root.ok = true;
                }
            }
        }
        onRunningChanged: {
            if (!running)
                root.values = [];
        }
    }
}
