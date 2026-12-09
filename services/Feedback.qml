pragma Singleton

import QtQuick
import Quickshell
import qs.theme

// Retours visuels éphémères (SPEC §7) : OSD (icône + barre + %) et toasts.
Singleton {
    id: root

    property string osdIcon: ""
    property real osdValue: 0
    property bool osdVisible: false
    // Reste vrai le temps du fondu de sortie (chargement de la fenêtre)
    property bool osdLoaded: false

    property string toastText: ""
    property string toastIcon: ""
    property bool toastVisible: false
    property bool toastLoaded: false

    function osd(icon: string, value: real): void {
        osdIcon = icon;
        osdValue = value;
        osdVisible = true;
        osdLoaded = true;
        osdTimer.restart();
    }

    function toast(text: string, icon: string): void {
        toastText = text;
        toastIcon = icon;
        toastVisible = true;
        toastLoaded = true;
        toastTimer.restart();
    }

    Timer {
        id: osdTimer

        interval: 1400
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

    Timer {
        id: toastTimer

        interval: 3000
        onTriggered: {
            root.toastVisible = false;
            toastUnload.restart();
        }
    }

    Timer {
        id: toastUnload

        interval: Theme.durNormal + 120
        onTriggered: root.toastLoaded = root.toastVisible
    }
}
