pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Sélecteur de fenêtres Alt + Tab (SPEC §10) : toutes les fenêtres, workspaces spéciaux
// compris, de la plus récemment utilisée à la plus ancienne.
Singleton {
    id: root

    property bool open: false
    property int index: 0
    // Adresses (sans « 0x »), la plus récemment active d'abord
    property var mru: []

    readonly property var windows: {
        const all = Hyprland.toplevels.values.filter(t => t.workspace !== null);
        const rank = a => {
            const i = mru.indexOf(norm(a));
            return i < 0 ? mru.length : i;
        };
        return all.slice().sort((a, b) => rank(a.address) - rank(b.address));
    }

    function norm(address: string): string {
        return (address ?? "").replace(/^0x/, "");
    }

    // Premier appui : ouvre sur la fenêtre précédente ; ensuite, avance ou recule
    function step(delta: int): void {
        const n = windows.length;
        if (n === 0)
            return;
        if (!open) {
            Hyprland.refreshToplevels();
            index = n > 1 ? (delta > 0 ? 1 : n - 1) : 0;
            open = true;
            return;
        }
        index = (index + delta + n) % n;
    }

    function commit(): void {
        const target = windows[index];
        open = false;
        if (target)
            focusWindow(target);
    }

    function cancel(): void {
        open = false;
    }

    function focusWindow(t: HyprlandToplevel): void {
        const ws = t.workspace;
        const monitor = ws?.monitor?.name ?? Hyprland.focusedMonitor?.name ?? "";
        const openSpecial = Workspaces.specialOn(monitor);
        const targetSpecial = ws?.name?.startsWith("special:") ? ws.name.slice(8) : "";
        // Referme le workspace spécial ouvert si la fenêtre n'y est pas, ouvre le sien sinon
        if (openSpecial !== "" && openSpecial !== targetSpecial)
            Workspaces.toggleSpecial(openSpecial);
        if (targetSpecial !== "" && openSpecial !== targetSpecial)
            Workspaces.toggleSpecial(targetSpecial);
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${norm(t.address)}" })`);
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name !== "activewindowv2" || event.data === "")
                return;
            const a = root.norm(event.data);
            root.mru = [a].concat(root.mru.filter(x => x !== a)).slice(0, 64);
        }
    }
}
