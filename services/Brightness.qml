pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Luminosité (portable) via brightnessctl. Les touches de luminosité passent par les
// raccourcis globaux brightnessUp / brightnessDown (services/Shortcuts.qml), ce qui affiche l'OSD.
Singleton {
    id: root

    readonly property bool available: Config.hasBrightness
    property real value: 0

    function refresh(): void {
        if (available && !reader.running)
            reader.running = true;
    }

    function set(v: real, osd: bool): void {
        if (!available)
            return;
        value = Math.max(0.01, Math.min(1, v));
        Quickshell.execDetached(["brightnessctl", "-q", "s", `${Math.round(value * 100)}%`]);
        if (osd && Panels.open !== "control")
            Feedback.osd("sun", value);
    }

    function step(delta: real): void {
        set(value + delta, true);
    }

    Component.onCompleted: refresh()

    Process {
        id: reader

        // Sortie : périphérique,classe,courant,pourcentage,max
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                const cur = parseInt(f[2]), max = parseInt(f[4]);
                if (max > 0)
                    root.value = cur / max;
            }
        }
    }
}
