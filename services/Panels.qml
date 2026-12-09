pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.theme

// Panneau ou menu ouvert (un seul à la fois) et écran où il s'affiche.
Singleton {
    id: root

    // Panneau ouvert : "" | "session" | "specials" | …
    property string open: ""
    readonly property string shown: open
    // Panneau qui se replie : il reste chargé le temps de son animation, puis le temps
    // qu'une image transparente soit affichée. Hyprland garde la dernière image d'une
    // fenêtre qui se ferme et la fait disparaître en fondu : elle doit être vide.
    property string closing: ""
    property string previous: ""
    // Fenêtres chargées. Modifiée seulement par onOpenChanged et le minuteur, jamais
    // recalculée par une liaison : sinon, selon l'ordre des mises à jour, une fenêtre
    // pouvait être détruite dans la même image que sa carte.
    property var loadedNames: []
    property ShellScreen screen: null
    // Barre de chaque écran (nom d'écran → fenêtre), pour les focus grabs
    property var bars: ({})

    // Vues du launcher : une seule fenêtre, plusieurs contenus
    readonly property var launcherViews: ["launcher", "keybinds", "wallpapers", "themes", "clipboard"]
    // Texte à placer dans la recherche à la prochaine ouverture (« : » pour les emoji)
    property string launcherQuery: ""
    readonly property bool launcherLoaded: loadedNames.some(n => launcherViews.includes(n))

    // Îlot central et anciens panneaux devenus ses vues (coins actifs, IPC :
    // qs -c frost ipc call panels toggle island|media|calendar|weather)
    readonly property var islandViews: ({ island: "overview", media: "media", calendar: "clock", weather: "weather" })

    function toggle(name: string, scr: ShellScreen): void {
        if (islandViews[name] !== undefined) {
            Island.toggleView(islandViews[name], scr);
            return;
        }
        if (open === name) {
            close();
            return;
        }
        show(name, scr);
    }

    function show(name: string, scr: ShellScreen): void {
        // Passer d'une vue du launcher à l'autre garde l'écran courant
        if (!(launcherViews.includes(open) && launcherViews.includes(name)))
            screen = scr ?? focusedScreen();
        open = name;
    }

    function close(): void {
        open = "";
    }

    // Section à afficher à la prochaine ouverture des Paramètres (lue par Settings.qml)
    property string settingsSection: ""
    // Dernière section ouverte : la fenêtre est déchargée à la fermeture
    property string lastSettingsSection: ""

    function showSettings(section: string): void {
        settingsSection = section;
        show("settings", null);
    }

    // Sous-page du centre de contrôle à afficher à son ouverture (lue par ControlCenter.qml)
    property string controlPage: ""

    function showControl(page: string): void {
        controlPage = page;
        show("control", null);
    }

    onOpenChanged: {
        if (open !== "" && !loadedNames.includes(open))
            loadedNames = loadedNames.concat([open]);
        if (previous !== "" && previous !== open) {
            closing = previous;
            closeDelay.restart();
        }
        previous = open;
    }

    Timer {
        id: closeDelay

        interval: Theme.durNormal + 120
        onTriggered: {
            root.closing = "";
            root.loadedNames = root.loadedNames.filter(n => n === root.open);
        }
    }

    // Fenêtre du panneau à garder chargée (ouvert, ou en train de se replier)
    function loaded(name: string): bool {
        return loadedNames.includes(name);
    }

    function isOpen(name: string, scr: ShellScreen): bool {
        return open === name && (scr === null || screen === scr);
    }

    function focusedScreen(): ShellScreen {
        const name = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null;
    }

    function registerBar(scr: ShellScreen, win: var): void {
        const b = Object.assign({}, bars);
        b[scr.name] = win;
        bars = b;
    }

    function barFor(scr: ShellScreen): var {
        return scr ? bars[scr.name] ?? null : null;
    }

    // Fond de la surface de chaque écran (bar/Bar.qml), toujours affiché : porte
    // l'inhibiteur de veille, que la barre masquée en plein écran ne pourrait pas porter
    property var surfaces: ({})

    function registerSurface(scr: ShellScreen, win: var): void {
        const b = Object.assign({}, surfaces);
        b[scr.name] = win;
        surfaces = b;
    }

    function surfaceFor(scr: ShellScreen): var {
        return scr ? surfaces[scr.name] ?? null : null;
    }
}
