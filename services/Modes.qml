pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

// Modes (SPEC §8) : décrits dans config/modes.json (nom, icône, description,
// commandes d'entrée et de sortie, profil d'énergie, « effects »: false pour couper flou
// et animations). Mode courant persisté et réappliqué au démarrage.
Singleton {
    id: root

    property var definitions: ({})
    property bool definitionsLoaded: false
    property bool vrInstalled: false
    property bool vrChecked: false
    property bool applied: false

    readonly property var list: (definitions[Config.modes] ?? []).filter(m => m.requires !== "vr" || (Config.vr && vrInstalled))
    readonly property var defaultMode: list.find(m => m.default) ?? list[0] ?? null
    readonly property var current: list.find(m => m.id === Config.state.mode) ?? defaultMode
    readonly property bool isDefault: current === defaultMode
    // Flou et animations d'Hyprland coupés (services/Design.qml, hypr/hyprland.lua) : un
    // état, pas une commande, pour que rien ne les rallume (fin de partie, réglage, rechargement)
    readonly property bool lowEffects: current?.effects === false
    readonly property string label: Config.modes === "power-profiles" ? "Profil d'énergie" : "Mode"
    readonly property bool ready: Config.ready && definitionsLoaded && vrChecked

    function set(id: string): void {
        const target = list.find(m => m.id === id);
        if (!target || target === current)
            return;
        if (current)
            run(current.exit);
        Config.state.mode = target.id;
        apply(target);
        Feedback.toast(`${label} : ${target.name}`, target.icon);
    }

    function next(): void {
        if (list.length === 0)
            return;
        set(list[(list.indexOf(current) + 1) % list.length].id);
    }

    function apply(mode: var): void {
        run(mode.enter);
        if (mode.profile)
            setProfile(mode.profile);
        applied = true;
    }

    function run(commands: var): void {
        for (const c of commands ?? [])
            Quickshell.execDetached(["sh", "-c", c]);
    }

    function setProfile(name: string): void {
        const p = ({
                "power-saver": PowerProfile.PowerSaver,
                "balanced": PowerProfile.Balanced,
                "performance": PowerProfile.Performance
            })[name];
        if (p !== undefined)
            PowerProfiles.profile = p;
    }

    onReadyChanged: {
        if (ready && !applied && current)
            apply(current);
    }

    FileView {
        path: Quickshell.shellPath("config/modes.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.definitions = JSON.parse(text());
            } catch (e) {
                console.warn("frost: modes.json illisible :", e);
            }
            root.definitionsLoaded = true;
        }
    }

    // Le mode VR n'est proposé que si WiVRn est installé
    Process {
        running: true
        command: ["sh", "-c", "command -v wivrn-server"]
        onExited: code => {
            root.vrInstalled = code === 0;
            root.vrChecked = true;
        }
    }
}
