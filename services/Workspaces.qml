pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Workspaces normaux 1 à 6 et workspaces spéciaux (SPEC §5, §10).
Singleton {
    id: root

    readonly property int count: Config.state.workspaceCount
    readonly property var specials: [
        { name: "music", icon: "music", label: "Musique" },
        { name: "chat", icon: "message-circle", label: "Discussion" },
        { name: "notes", icon: "notebook-pen", label: "Notes" }
    ]
    // Workspace spécial affiché sur chaque écran (nom d'écran → nom sans « special: »)
    property var activeSpecial: ({})

    // 1 à 6, plus le workspace actif s'il est au-delà (atteint par un autre raccourci)
    function ids(monitor: HyprlandMonitor): var {
        const list = [];
        for (let i = 1; i <= count; i++)
            list.push(i);
        const active = monitor?.activeWorkspace?.id ?? 0;
        if (active > count)
            list.push(active);
        return list;
    }

    function occupied(id: int): bool {
        const ws = Hyprland.workspaces.values.find(w => w.id === id);
        return ws !== undefined && ws.toplevels.values.length > 0;
    }

    function specialOccupied(name: string): bool {
        const ws = Hyprland.workspaces.values.find(w => w.name === `special:${name}`);
        return ws !== undefined && ws.toplevels.values.length > 0;
    }

    function specialOn(monitorName: string): string {
        return activeSpecial[monitorName] ?? "";
    }

    function specialIcon(name: string): string {
        return specials.find(s => s.name === name)?.icon ?? "layers";
    }

    function focus(id: int): void {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = "${id}" })`);
    }

    function toggleSpecial(name: string): void {
        Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${name}")`);
    }

    function setSpecial(monitorName: string, wsName: string): void {
        const s = Object.assign({}, activeSpecial);
        s[monitorName] = wsName.replace(/^special:/, "");
        activeSpecial = s;
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            // activespecial>>special:music,HDMI-A-1  (nom vide à la fermeture)
            if (event.name !== "activespecial")
                return;
            const [ws, monitor] = event.parse(2);
            root.setSpecial(monitor, ws);
        }
    }

    // État initial : workspace spécial déjà ouvert au démarrage du shell
    Process {
        running: true
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    for (const m of JSON.parse(text))
                        root.setSpecial(m.name, m.specialWorkspace?.name ?? "");
                } catch (e) {
                    console.warn("frost: hyprctl monitors illisible :", e);
                }
            }
        }
    }
}
