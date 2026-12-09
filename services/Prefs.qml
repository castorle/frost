pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Réglages système appliqués à Hyprland (Paramètres → Écran, Clavier, Souris et pavé tactile, Applis,
// Fenêtres).
//
// - Souris, pavé tactile, fréquence variable : valeurs simples de state.json, lues par
//   hypr/hyprland.lua au démarrage et appliquées en direct ici.
// - Écrans, applis par défaut et applis au démarrage : écrits dans
//   ~/.local/state/frost/hyprland.lua (chargé par hypr/hyprland.lua après sa config),
//   pour qu'ils soient en place dès le démarrage, sans attendre le shell.
// - Pavé tactile coupé quand une souris est branchée : suivi des branchements par udev
//   (aucune scrutation), appliqué par une règle de périphérique d'Hyprland.
Singleton {
    id: root

    readonly property var s: Config.state
    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/frost`

    // ── Outils ───────────────────────────────────────────────────────────────

    function lua(v: var): string {
        return `"${String(v).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n")}"`;
    }

    function shq(a: string): string {
        return /^[\w@%+=:,./-]+$/.test(a) ? a : `'${a.replace(/'/g, "'\\''")}'`;
    }

    function dispatch(code: string): void {
        Quickshell.execDetached(["hyprctl", "dispatch", `function() ${code} end`]);
    }

    // ── Souris, pavé tactile, fréquence variable ─────────────────────────────

    // Clavier, souris, pavé tactile, focus, disposition, VRR, fenêtres flottantes
    readonly property string inputLua: `hl.config({ input = { kb_layout = ${lua(s.kbLayout)}, kb_variant = ${lua(s.kbVariant)}, kb_options = ${lua(s.kbOptions)}, follow_mouse = ${s.focusMode === "click" ? 0 : 1}, sensitivity = ${s.mouseSensitivity}, accel_profile = ${lua(s.mouseAccel)}, natural_scroll = ${s.mouseNatural}, touchpad = { natural_scroll = ${s.touchpadNatural}, scroll_factor = ${s.touchpadScroll}, tap_to_click = ${s.touchpadTap}, disable_while_typing = ${s.touchpadDwt} } }, general = { layout = ${lua(s.layoutMode)} }, misc = { vrr = ${s.vrr} } })
if _G.frostFloat then pcall(function() _G.frostFloat:set_enabled(false) end) end
_G.frostFloat = ${s.floatDefault ? 'hl.window_rule({ match = { class = "^.*$" }, float = true })' : "nil"}`
    property string appliedInput: ""

    onInputLuaChanged: applyInput.restart()

    Timer {
        id: applyInput

        interval: 120
        onTriggered: {
            if (!Config.ready)
                return;
            // Au démarrage, Hyprland a déjà lu ces valeurs dans state.json
            if (root.appliedInput !== "" && root.appliedInput !== root.inputLua)
                root.dispatch(root.inputLua);
            root.appliedInput = root.inputLua;
        }
    }

    // ── Pavé tactile coupé quand une souris est branchée ─────────────────────

    property var touchpads: []
    property var mice: []
    readonly property bool hasTouchpad: touchpads.length > 0
    readonly property bool touchpadOff: s.touchpadAutoOff && mice.length > 0

    function scanDevices(): void {
        if (!devices.running)
            devices.running = true;
    }

    function applyTouchpad(): void {
        if (touchpads.length > 0)
            dispatch(touchpads.map(n => `hl.device({ name = ${lua(n)}, enabled = ${!touchpadOff} })`).join("\n"));
    }

    onTouchpadOffChanged: applyTouchpad()

    Process {
        id: devices

        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const names = JSON.parse(text).mice.map(m => m.name);
                    root.touchpads = names.filter(n => /touchpad|trackpad|glidepoint/i.test(n));
                    // Sous-périphériques des claviers et récepteurs, virtuels : pas des souris
                    root.mice = names.filter(n => !/touchpad|trackpad|glidepoint|trackpoint|keyboard|consumer-control|system-control|virtual|ydotool|power|video-bus|pen|stylus|wacom|tablet/i.test(n));
                } catch (e) {}
            }
        }
    }

    // Branchements : événements udev du sous-système input, regroupés
    Process {
        running: Config.ready && root.s.touchpadAutoOff && root.hasTouchpad
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=input"]
        stdout: SplitParser {
            onRead: line => {
                if (/^UDEV/.test(line))
                    rescan.restart();
            }
        }
    }

    Timer {
        id: rescan

        interval: 600
        onTriggered: root.scanDevices()
    }

    // ── Écrans ───────────────────────────────────────────────────────────────

    // Écrans tels que Hyprland les décrit (hyprctl monitors -j)
    property var monitors: []
    readonly property var scales: [1, 1.25, 1.5, 1.75, 2]
    // Changement de mode en attente de confirmation : { key, output, prev, next }
    // (state.monitors : { "<description>": { output, mode, scale } })
    property var pending: null
    property int countdown: 0

    function refreshMonitors(): void {
        if (!monitorsProc.running)
            monitorsProc.running = true;
    }

    function keyOf(m: var): string {
        return m.description || m.name;
    }

    function outputOf(m: var): string {
        return m.description ? `desc:${m.description}` : m.name;
    }

    function currentMode(m: var): string {
        return `${m.width}x${m.height}@${Number(m.refreshRate).toFixed(2)}`;
    }

    // Modes proposés : « 1920x1080@60.00 », sans doublons
    function modesOf(m: var): var {
        return [...new Set((m.availableModes ?? []).map(x => x.replace(/Hz$/, "")))];
    }

    function resolutionsOf(m: var): var {
        return [...new Set(modesOf(m).map(x => x.split("@")[0]))];
    }

    function ratesOf(m: var, res: string): var {
        return modesOf(m).filter(x => x.startsWith(`${res}@`)).map(x => x.split("@")[1]).sort((a, b) => b - a);
    }

    function monitorLua(output: string, spec: var): string {
        return `hl.monitor({ output = ${lua(output)}, mode = ${lua(spec.mode)}, position = "auto", scale = ${spec.scale} })`;
    }

    // Résolution ou fréquence : appliquée tout de suite, gardée seulement si confirmée
    // dans les 15 s (sinon retour à l'ancien mode : écran noir ou illisible)
    function tryMode(m: var, mode: string): void {
        if (pending)
            revert();
        const prev = { output: outputOf(m), mode: currentMode(m), scale: m.scale };
        const next = { output: outputOf(m), mode, scale: m.scale };
        pending = { key: keyOf(m), output: outputOf(m), prev, next };
        countdown = 15;
        confirmTimer.restart();
        dispatch(monitorLua(outputOf(m), next));
        refreshLater.restart();
    }

    function keep(): void {
        if (!pending)
            return;
        save(pending.key, pending.next);
        pending = null;
        confirmTimer.stop();
    }

    function revert(): void {
        if (!pending)
            return;
        dispatch(monitorLua(pending.output, pending.prev));
        pending = null;
        confirmTimer.stop();
        refreshLater.restart();
    }

    function setScale(m: var, scale: real): void {
        const spec = { output: outputOf(m), mode: s.monitors[keyOf(m)]?.mode ?? currentMode(m), scale };
        dispatch(monitorLua(outputOf(m), spec));
        save(keyOf(m), spec);
        refreshLater.restart();
    }

    // Retour au mode préféré de l'écran, échelle 1
    function resetMonitor(m: var): void {
        const all = Object.assign({}, s.monitors);
        delete all[keyOf(m)];
        s.monitors = all;
        dispatch(monitorLua(outputOf(m), { mode: "preferred", scale: 1 }));
        refreshLater.restart();
    }

    function save(key: string, spec: var): void {
        const all = Object.assign({}, s.monitors);
        all[key] = spec;
        s.monitors = all;
    }

    Timer {
        id: confirmTimer

        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown -= 1;
            if (root.countdown <= 0) {
                root.revert();
                Feedback.toast("Ancien mode d'affichage rétabli", "monitor");
            }
        }
    }

    Timer {
        id: refreshLater

        interval: 700
        onTriggered: root.refreshMonitors()
    }

    Process {
        id: monitorsProc

        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.monitors = JSON.parse(text);
                } catch (e) {}
            }
        }
    }

    // ── Applis par défaut et au démarrage ────────────────────────────────────

    readonly property var roles: [
        { id: "terminal", label: "Terminal", shortcut: "Super + T", categories: ["TerminalEmulator"], fallback: "kitty", command: "kitty" },
        { id: "browser", label: "Navigateur", shortcut: "Super + W", categories: ["WebBrowser"], fallback: "zen", command: "zen-browser" },
        { id: "files", label: "Fichiers", shortcut: "Super + E", categories: ["FileManager"], fallback: "thunar", command: "thunar" },
        { id: "editor", label: "Éditeur de code", shortcut: "Super + C", categories: ["TextEditor", "IDE"], fallback: "codium", command: "codium" }
    ]
    readonly property var entries: DesktopEntries.applications.values
    readonly property bool entriesReady: entries.length > 0

    function entry(id: string): var {
        return entries.find(e => e.id === id) ?? null;
    }

    function candidates(role: var): var {
        // Sans les démons (foot --server) : pas des applis à ouvrir
        return entries.filter(e => !e.noDisplay && !/--(server|daemon)\b/.test(e.execString) && e.categories.some(c => role.categories.includes(c))).sort((a, b) => a.name.localeCompare(b.name, "fr"));
    }

    function appId(role: var): string {
        const id = s.apps[role.id];
        return id && entry(id) ? id : role.fallback;
    }

    function setApp(role: var, id: string): void {
        const apps = Object.assign({}, s.apps);
        apps[role.id] = id;
        s.apps = apps;
        // Aussi pour les liens et dossiers ouverts par les autres applis
        if (role.id === "browser")
            Quickshell.execDetached(["xdg-settings", "set", "default-web-browser", `${id}.desktop`]);
        else if (role.id === "files")
            Quickshell.execDetached(["xdg-mime", "default", `${id}.desktop`, "inode/directory"]);
    }

    // Commande d'une entrée ; les applis en terminal (nvim…) s'ouvrent dans le terminal choisi
    function commandOf(id: string, fallback: string): string {
        const e = entry(id);
        if (!e)
            return fallback;
        const cmd = e.command.map(a => shq(a)).join(" ");
        if (!e.runInTerminal)
            return cmd;
        const term = commandOf(appId(roles[0]), "kitty");
        return /^(kitty|foot|footclient)\b/.test(term) ? `${term} ${cmd}` : `${term} -e ${cmd}`;
    }

    function toggleAutostart(id: string): void {
        s.autostart = s.autostart.includes(id) ? s.autostart.filter(x => x !== id) : s.autostart.concat([id]);
    }

    readonly property string appsLua: `FROST_APPS = { ${roles.map(r => `${r.id} = ${lua(commandOf(appId(r), r.command))}`).join(", ")} }`
    readonly property string autostartLua: `FROST_AUTOSTART = { ${s.autostart.filter(id => entry(id)).map(id => lua(commandOf(id, ""))).join(", ")} }`
    property string appliedApps: ""

    onAppsLuaChanged: applyApps.restart()

    Timer {
        id: applyApps

        interval: 120
        onTriggered: {
            if (!Config.ready || !root.entriesReady)
                return;
            if (root.appliedApps !== "" && root.appliedApps !== root.appsLua)
                root.dispatch(root.appsLua);
            root.appliedApps = root.appsLua;
        }
    }

    // ── Fichier chargé par Hyprland ──────────────────────────────────────────

    readonly property string generated: {
        const mons = Object.values(s.monitors).filter(m => m.output).map(m => monitorLua(m.output, m));
        return ["-- Généré par frost (services/Prefs.qml) : Paramètres. Ne pas modifier.", appsLua, autostartLua, ...mons, ""].join("\n");
    }

    onGeneratedChanged: write.restart()

    Timer {
        id: write

        interval: 300
        onTriggered: {
            // Entrées .desktop pas encore lues : commandes inconnues, rien à écrire
            if (Config.ready && root.entriesReady && genFile.loaded && genFile.text() !== root.generated)
                genFile.setText(root.generated);
        }
    }

    FileView {
        id: genFile

        property bool loaded: false

        path: `${root.stateDir}/hyprland.lua`
        printErrors: false
        onLoaded: {
            loaded = true;
            write.restart();
        }
        onLoadFailed: {
            loaded = true;
            Quickshell.execDetached(["mkdir", "-p", root.stateDir]);
            write.restart();
        }
    }

    // ── Démarrage et suivi ───────────────────────────────────────────────────

    onEntriesReadyChanged: {
        write.restart();
        applyApps.restart();
    }

    function init(): void {
        applyInput.restart();
        write.restart();
        scanDevices();
        refreshMonitors();
    }

    Component.onCompleted: {
        if (Config.ready)
            init();
    }

    Connections {
        target: Config

        function onReadyChanged(): void {
            if (Config.ready)
                root.init();
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "monitoradded" || event.name === "monitorremoved")
                refreshLater.restart();
            // Un rechargement oublie la règle du pavé tactile (et le mode en essai)
            if (event.name === "configreloaded") {
                root.pending = null;
                confirmTimer.stop();
                root.applyTouchpad();
                refreshLater.restart();
            }
        }
    }
}
