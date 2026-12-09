pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// Agent polkit de frost (remplace hyprpolkitagent) : les demandes d'autorisation
// (pkexec, montage de disques, NetworkManager…) s'affichent dans overlays/PolkitDialog.qml.
// Un seul agent par session : aucun autre ne doit tourner.
Singleton {
    id: root

    readonly property bool active: agent.isActive
    readonly property var flow: agent.flow
    readonly property bool registered: agent.isRegistered
    // Fenêtre retirée seulement après une image vide (voir Panels.closing)
    property bool windowLoaded: false

    onActiveChanged: {
        if (active)
            windowLoaded = true;
        else
            linger.restart();
    }

    Timer {
        id: linger

        interval: 120
        onTriggered: root.windowLoaded = root.active
    }

    PolkitAgent {
        id: agent
    }
}
