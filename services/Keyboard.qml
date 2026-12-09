pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Disposition clavier (SPEC §5.6, §10) : suit l'event activelayout de Hyprland.
// Dispositions, variantes et options choisies dans Paramètres → Clavier
// (state.json : kbLayout, kbVariant, kbOptions ; appliquées par services/Prefs.qml).
Singleton {
    id: root

    // Code de la disposition active : "FR", "US"…
    property string layout: ""
    property int activeIndex: 0
    readonly property string layoutName: ({ FR: "AZERTY", US: "QWERTY" })[layout] ?? layout
    readonly property bool available: layout !== ""

    // Dispositions choisies : [{ layout: "fr", variant: "" }, …]
    readonly property var layouts: {
        const l = Config.state.kbLayout.split(","), v = Config.state.kbVariant.split(",");
        return l.filter(x => x !== "").map((x, i) => ({ layout: x, variant: v[i] ?? "" }));
    }
    readonly property var options: Config.state.kbOptions.split(",").filter(o => o !== "")

    // Options proposées (XKB)
    readonly property var optionChoices: [
        { group: "caps", title: "Verr. Maj", choices: [{ id: "", label: "Normal" }, { id: "caps:escape", label: "Échap" }, { id: "caps:swapescape", label: "Échange avec Échap" }, { id: "ctrl:nocaps", label: "Ctrl" }] },
        { group: "compose", title: "Touche Compose", choices: [{ id: "", label: "Aucune" }, { id: "compose:menu", label: "Menu" }, { id: "compose:rctrl", label: "Ctrl droit" }] }
    ]

    // Catalogue XKB (evdev.lst), lu à la demande : dispositions et variantes
    property var catalog: []
    property bool catalogLoaded: false

    function loadCatalog(): void {
        if (!catalogLoaded)
            catalogFile.path = "/usr/share/X11/xkb/rules/evdev.lst";
    }

    function describe(entry: var): string {
        const c = catalog.find(x => x.layout === entry.layout && x.variant === entry.variant);
        return c ? c.name : entry.variant ? `${entry.layout} (${entry.variant})` : entry.layout;
    }

    function save(list: var): void {
        Config.state.kbLayout = list.map(x => x.layout).join(",");
        Config.state.kbVariant = list.map(x => x.variant).join(",");
    }

    function addLayout(entry: var): void {
        if (layouts.length >= 4 || layouts.some(x => x.layout === entry.layout && x.variant === entry.variant))
            return;
        save(layouts.concat([{ layout: entry.layout, variant: entry.variant }]));
    }

    function removeLayout(index: int): void {
        if (layouts.length > 1)
            save(layouts.filter((_, i) => i !== index));
    }

    // Monte d'un rang (la première est celle de démarrage)
    function raiseLayout(index: int): void {
        if (index <= 0)
            return;
        const l = layouts.slice();
        [l[index - 1], l[index]] = [l[index], l[index - 1]];
        save(l);
    }

    // Une option par groupe (caps:…, compose:…) ; "" retire celle du groupe
    function optionOf(group: string): string {
        return options.find(o => o.startsWith(group === "caps" ? "caps:" : `${group}:`) || (group === "caps" && o === "ctrl:nocaps")) ?? "";
    }

    function setOption(group: string, id: string): void {
        const current = optionOf(group);
        const rest = options.filter(o => o !== current);
        Config.state.kbOptions = (id ? rest.concat([id]) : rest).join(",");
    }

    function select(index: int): void {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(index)]);
    }

    function toggle(): void {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
    }

    function refresh(): void {
        probe.running = true;
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland

        // L'event ne donne que le nom long (« French ») : on relit l'index actif
        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "activelayout" || event.name === "configreloaded")
                root.refresh();
        }
    }

    // Dispositions changées dans Paramètres : appliquées par Prefs, puis relues
    onLayoutsChanged: refreshLater.restart()

    Timer {
        id: refreshLater

        interval: 500
        onTriggered: root.refresh()
    }

    Process {
        id: probe

        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards ?? [];
                    const kb = kbs.find(k => k.main) ?? kbs[0];
                    const codes = (kb?.layout ?? "").split(",");
                    root.activeIndex = kb?.active_layout_index ?? 0;
                    root.layout = (codes[root.activeIndex] ?? "").toUpperCase();
                } catch (e) {
                    root.layout = "";
                }
            }
        }
    }

    FileView {
        id: catalogFile

        printErrors: false
        onLoaded: {
            const out = [];
            let section = "";
            for (const line of text().split("\n")) {
                if (line.startsWith("! ")) {
                    section = line.slice(2).trim();
                    continue;
                }
                const m = /^\s+(\S+)\s+(.+)$/.exec(line);
                if (!m)
                    continue;
                if (section === "layout")
                    out.push({ layout: m[1], variant: "", name: m[2] });
                else if (section === "variant") {
                    // « azerty   fr: French (AZERTY) »
                    const v = /^(\S+):\s*(.+)$/.exec(m[2]);
                    if (v)
                        out.push({ layout: v[1], variant: m[1], name: v[2] });
                }
            }
            root.catalog = out;
            root.catalogLoaded = true;
        }
    }
}
