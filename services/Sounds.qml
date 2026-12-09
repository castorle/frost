pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Sons d'interface (Paramètres → Son), coupés par défaut : notification, capture, volume,
// branchement d'un appareil USB. Thème de sons freedesktop, joués par pw-play.
Singleton {
    id: root

    readonly property var s: Config.state
    readonly property string dir: "/usr/share/sounds/freedesktop/stereo"
    // Évènement → [fichier, réglage qui l'active]
    readonly property var events: ({
            notification: ["message-new-instant", "soundNotif"],
            capture: ["camera-shutter", "soundCapture"],
            volume: ["audio-volume-change", "soundVolumeKeys"],
            deviceAdded: ["device-added", "soundDevices"],
            deviceRemoved: ["device-removed", "soundDevices"],
            test: ["complete", ""]
        })
    property real last: 0

    function play(event: string): void {
        const e = events[event];
        if (!s.sounds || !e || (e[1] !== "" && !s[e[1]]))
            return;
        // Pas d'avalanche (volume maintenu, plusieurs notifications d'un coup)
        const now = Date.now();
        if (now - last < 80)
            return;
        last = now;
        Quickshell.execDetached(["pw-play", "--volume", s.soundVolume.toFixed(2), `${dir}/${e[0]}.oga`]);
    }

    // Branchements USB (périphériques entiers, pas leurs interfaces), seulement si utile
    Process {
        running: Config.ready && root.s.sounds && root.s.soundDevices
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=usb/usb_device"]
        stdout: SplitParser {
            onRead: line => {
                if (/^UDEV.* add /.test(line))
                    root.play("deviceAdded");
                else if (/^UDEV.* remove /.test(line))
                    root.play("deviceRemoved");
            }
        }
    }
}
