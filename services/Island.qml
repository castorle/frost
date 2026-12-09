pragma Singleton

import QtQuick
import Quickshell
import qs.theme

// Îlot central (ISLAND_SPEC) : état de la vue, pour la pilule de la barre et la fenêtre
// island/IslandWindow.qml. L'îlot est un panneau comme les autres pour Panels (« island »),
// donc un seul panneau ouvert à la fois et même focus grab ; la vue détaillée vit ici.
Singleton {
    id: root

    // Vue affichée quand l'îlot est ouvert : "overview" | "media" | "clock" | "weather"
    property string detail: "overview"
    readonly property bool open: Panels.open === "island"
    // closed | overview | media | clock | weather
    readonly property string view: open ? detail : "closed"

    // Réglages de vue gardés d'une ouverture à l'autre
    property bool lyricsExpanded: false
    // "days" | "hours"
    property string weatherMode: "days"

    // Clic sur la pilule : fermé → dashboard, dashboard → fermé, vue détaillée → dashboard
    function pillClicked(scr: ShellScreen): void {
        if (!Panels.isOpen("island", scr)) {
            detail = "overview";
            Panels.show("island", scr);
        } else if (detail === "overview") {
            Panels.close();
        } else {
            detail = "overview";
        }
    }

    // Tuile du dashboard
    function go(v: string): void {
        detail = v;
    }

    // Échap : un niveau en arrière
    function back(): void {
        if (detail !== "overview")
            detail = "overview";
        else
            Panels.close();
    }

    // Ouverture directe d'une vue (coins actifs, IPC : panels toggle media|calendar|weather)
    function toggleView(v: string, scr: ShellScreen): void {
        if (Panels.isOpen("island", scr) && detail === v) {
            Panels.close();
            return;
        }
        detail = v;
        Panels.show("island", scr);
    }

    // Molette sur le média de la pilule : volume du lecteur (±5 %), sinon de la sortie
    // audio (l'OSD habituel s'affiche alors en bas)
    function volumeStep(steps: int, scr: ShellScreen): void {
        const p = Media.player;
        if (p && p.canControl && p.volumeSupported) {
            p.volume = Math.max(0, Math.min(1, Math.round((p.volume + 0.05 * steps) * 100) / 100));
            if (!open) {
                osdValue = p.volume;
                osdScreen = scr;
                osdVisible = true;
                osdLoaded = true;
                osdTimer.restart();
            }
        } else if (Audio.sink?.audio) {
            Audio.setVolume(Audio.volume + 0.05 * steps);
        }
    }

    // Petit OSD de volume sous la pilule (island/VolumeOsd.qml)
    property real osdValue: 0
    property bool osdVisible: false
    property bool osdLoaded: false
    property ShellScreen osdScreen: null

    onOpenChanged: {
        if (open)
            osdVisible = false;
    }

    Timer {
        id: osdTimer

        interval: 1000
        onTriggered: {
            root.osdVisible = false;
            osdUnload.restart();
        }
    }

    Timer {
        id: osdUnload

        interval: Theme.durNormal + 120
        onTriggered: root.osdLoaded = root.osdVisible
    }
}
