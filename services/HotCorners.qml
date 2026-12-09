pragma Singleton

import QtQuick
import Quickshell
import qs.config

// Coins actifs (Paramètres → Souris et pavé tactile) : la souris poussée dans un coin de
// l'écran lance une action. Surfaces : overlays/HotCorners.qml.
Singleton {
    id: root

    readonly property var corners: [
        { id: "tl", label: "En haut à gauche" },
        { id: "tr", label: "En haut à droite" },
        { id: "bl", label: "En bas à gauche" },
        { id: "br", label: "En bas à droite" }
    ]
    readonly property var actions: [
        { id: "", label: "Rien" },
        { id: "launcher", label: "Lanceur" },
        { id: "control", label: "Centre de contrôle" },
        { id: "calendar", label: "Calendrier" },
        { id: "media", label: "Lecteur" },
        { id: "clipboard", label: "Presse-papier" },
        { id: "wallpapers", label: "Fonds d'écran" },
        { id: "settings", label: "Paramètres" },
        { id: "session", label: "Menu session" },
        { id: "lock", label: "Verrouiller" }
    ]
    // Coins utilisés
    readonly property var active: corners.map(c => c.id).filter(c => actionOf(c) !== "")

    function actionOf(corner: string): string {
        return Config.state.hotCorners[corner] ?? "";
    }

    function set(corner: string, action: string): void {
        const h = Object.assign({}, Config.state.hotCorners);
        if (action === "")
            delete h[corner];
        else
            h[corner] = action;
        Config.state.hotCorners = h;
    }

    function trigger(corner: string, screen: ShellScreen): void {
        const action = actionOf(corner);
        if (action === "lock")
            Session.lock();
        else if (action !== "")
            Panels.toggle(action, screen);
    }
}
