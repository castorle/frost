pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

// Mise en veille (SPEC §8, §12) : caféine, modes qui suspendent la veille, et
// plein écran automatique (DND + veille suspendue tant que le workspace affiché
// contient une fenêtre en plein écran). L'inhibiteur est porté par le fond de la barre.
//
// Délais (Paramètres → Veille et verrouillage) : écrits dans ~/.local/state/frost/hypridle.conf, que
// hypr/hyprland.lua passe à hypridle au démarrage ; hypridle est relancé quand ils
// changent ou quand le portable passe sur batterie (délais « Bat »).
Singleton {
    id: root

    property bool caffeine: false
    readonly property bool fullscreen: fullscreenOnMonitor(Hyprland.focusedMonitor)
    readonly property bool inhibit: caffeine || (Modes.current?.inhibit ?? false) || fullscreen

    readonly property var s: Config.state
    readonly property bool onBattery: Config.hasBattery && UPower.onBattery
    readonly property int lockAfter: onBattery ? s.idleLockBat : s.idleLock
    readonly property int screenAfter: onBattery ? s.idleScreenBat : s.idleScreen
    readonly property int suspendAfter: onBattery ? s.idleSuspendBat : s.idleSuspend
    readonly property string confPath: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/frost/hypridle.conf`

    // Délais proposés (secondes, 0 = jamais)
    readonly property var choices: [60, 120, 180, 300, 600, 900, 1800, 3600, 0]

    // Fenêtre en vrai plein écran sur ce workspace. hasFullscreen vaut aussi pour une
    // fenêtre agrandie (mode 1), qui laisse la barre visible : on regarde l'état des
    // fenêtres (protocole foreign-toplevel ; sans lui, on s'en tient à hasFullscreen).
    function realFullscreen(ws: var): bool {
        if (!(ws?.hasFullscreen ?? false))
            return false;
        return ws.toplevels.values.some(t => t.wayland?.fullscreen ?? true);
    }

    // Plein écran sur un écran : son workspace affiché, ou le workspace spécial ouvert
    // par-dessus (Discussion, Musique…), qu'Hyprland ne compte pas comme workspace actif
    function fullscreenOnMonitor(mon: var): bool {
        if (!mon)
            return false;
        const sp = Workspaces.specialOn(mon.name);
        const special = sp !== "" ? Hyprland.workspaces.values.find(w => w.name === `special:${sp}`) : null;
        return realFullscreen(mon.activeWorkspace) || realFullscreen(special);
    }

    function label(sec: int): string {
        if (sec === 0)
            return "Jamais";
        return sec < 3600 ? `${sec / 60} min` : `${sec / 3600} h`;
    }

    function toggleCaffeine(): void {
        caffeine = !caffeine;
    }

    readonly property string conf: {
        const listener = (t, on, resume) => t > 0 ? `\nlistener {\n    timeout = ${t}\n    on-timeout = ${on}${resume ? `\n    on-resume = ${resume}` : ""}\n}\n` : "";
        return `# Généré par frost (services/Idle.qml) : Paramètres → Veille et verrouillage. Ne pas modifier.
$lock_cmd = timeout 3 qs -c frost ipc call lock lock || pidof hyprlock || hyprlock -c ${Quickshell.shellPath("hypr/hyprlock.conf")}

general {
    lock_cmd = $lock_cmd
    before_sleep_cmd = loginctl lock-session
    inhibit_sleep = 3
}
` + listener(lockAfter, "loginctl lock-session") + listener(screenAfter, `hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })'`, `hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })'`) + listener(suspendAfter, "systemctl suspend");
    }

    onConfChanged: write.restart()

    // Regroupe les changements (sliders, branchement du chargeur)
    Timer {
        id: write

        interval: 400
        onTriggered: {
            if (Config.ready && confFile.loaded && confFile.text() !== root.conf)
                confFile.setText(root.conf);
        }
    }

    FileView {
        id: confFile

        property bool loaded: false

        path: root.confPath
        printErrors: false
        onLoaded: {
            loaded = true;
            write.restart();
        }
        onLoadFailed: {
            loaded = true;
            Quickshell.execDetached(["mkdir", "-p", root.confPath.replace(/\/[^/]+$/, "")]);
            write.restart();
        }
        // hypridle ne relit pas sa config : relancé avec la nouvelle
        onSaved: Quickshell.execDetached(["sh", "-c", 'pkill -x hypridle; exec setsid -f hypridle -c "$1" >/dev/null 2>&1', "sh", root.confPath])
    }
}
