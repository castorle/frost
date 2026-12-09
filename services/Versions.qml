pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Versions testées de Quickshell et d'Hyprland. L'installeur prend quickshell-git (AUR) et
// Hyprland suit les dépôts : une mise à jour peut changer une API (config Lua d'Hyprland,
// types de Quickshell) sans prévenir. Une fois par couple de versions, une notification
// signale celles qui diffèrent de ce qui a été testé (majeure.mineure).
Singleton {
    id: root

    // À mettre à jour avec le README (« Versions ») après avoir testé une nouvelle version
    readonly property var tested: ({ quickshell: "0.3", hyprland: "0.57" })
    property var found: ({})
    readonly property bool ready: Object.keys(found).length > 0

    // « 0.3.2 », « v0.57.1-12-gabc » → « 0.3 », « 0.57 »
    function minor(text: string): string {
        const m = /(\d+)\.(\d+)/.exec(text ?? "");
        return m ? `${m[1]}.${m[2]}` : "";
    }

    // Après le démarrage, pour ne pas le ralentir
    Timer {
        running: true
        interval: 20000
        onTriggered: probe.running = true
    }

    Process {
        id: probe

        command: ["sh", "-c", "echo \"qs $(qs --version 2>/dev/null | head -n1)\"; echo \"hypr $(hyprctl version -j 2>/dev/null | jq -r .tag 2>/dev/null)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const l of text.split("\n")) {
                    if (l.startsWith("qs "))
                        out.quickshell = root.minor(l.slice(3));
                    else if (l.startsWith("hypr "))
                        out.hyprland = root.minor(l.slice(5));
                }
                root.found = out;
                const diff = ["quickshell", "hyprland"].filter(k => out[k] !== "" && out[k] !== undefined && out[k] !== root.tested[k]);
                const key = diff.map(k => `${k}=${out[k]}`).join(",");
                if (diff.length > 0 && warned.text().trim() !== key) {
                    const names = { quickshell: "Quickshell", hyprland: "Hyprland" };
                    const lines = diff.map(k => `${names[k]} ${out[k]} (testé : ${root.tested[k]})`).join("\n");
                    console.warn(`frost: versions non testées : ${key}`);
                    Quickshell.execDetached(["notify-send", "-a", "frost", "-i", "dialog-warning", "Versions non testées", `${lines}\nSi quelque chose casse, le journal est dans « qs log -c frost ».`]);
                    warned.setText(key + "\n");
                }
            }
        }
    }

    // Dernier avertissement donné : pas de rappel à chaque démarrage
    FileView {
        id: warned

        path: Quickshell.statePath("versions-warned")
        printErrors: false
    }
}
