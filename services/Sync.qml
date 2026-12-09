pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Réglages partagés entre machines (Paramètres → Machine et synchro) : config/shared.json, suivi par
// git. Activé sur une machine, chaque réglage partagé modifié y est écrit, et le fichier
// reçu par « git pull » est appliqué aussitôt. Le reste de state.json reste propre à la
// machine : écrans, veille, batterie, applis, souris, dossiers, fond, ville de la météo
// (ce fichier est public sur GitHub).
Singleton {
    id: root

    readonly property var s: Config.state
    readonly property bool enabled: s.syncDesign
    readonly property var keys: Object.keys(Design.defaults).concat(["showLyrics", "theme", "dark", "darkAuto", "wallhavenTheme", "nightLightAuto", "nightLightTemp", "nightLightDim", "nightLightFade", "clock24", "clockSeconds", "clockDate", "weekStart", "weatherUnits", "kbLayout", "kbVariant", "kbOptions", "focusMode", "layoutMode", "floatDefault", "notifRules", "notifPosition", "notifTimeout", "lockMedia", "lockNotifs", "hotCorners", "sounds", "soundVolume", "soundNotif", "soundCapture", "soundVolumeKeys", "soundDevices", "captureFormat", "captureCopy", "recordFps", "recordQuality", "recordCursor", "clipHistory", "clipMax", "searchEngine"])
    // Réglages partagés de cette machine, dans un ordre stable
    readonly property string snapshot: {
        const out = {};
        for (const k of keys)
            out[k] = s[k];
        return JSON.stringify(out, null, 2) + "\n";
    }
    property bool applying: false
    property bool fileLoaded: false
    property bool fileExists: false
    property string lastSync: ""

    // Activation : la machine prend les réglages partagés s'ils existent, sinon les fournit
    function setEnabled(value: bool): void {
        s.syncDesign = value;
    }

    // Écrase les réglages partagés avec ceux de cette machine
    function share(): void {
        file.setText(snapshot);
    }

    function apply(): void {
        let data;
        try {
            data = JSON.parse(file.text());
        } catch (e) {
            return;
        }
        applying = true;
        for (const k of keys) {
            if (!(k in data) || JSON.stringify(data[k]) === JSON.stringify(s[k]))
                continue;
            // Thème et mode : passent par Appearance (couleurs des applis, gsettings)
            if (k === "theme")
                Appearance.setTheme(data[k]);
            else if (k === "darkAuto")
                Appearance.setDarkAuto(data[k]);
            else if (k === "dark" && !data.darkAuto)
                Appearance.setDark(data[k]);
            else if (k !== "dark")
                s[k] = data[k];
        }
        lastSync = Qt.formatTime(new Date(), "HH:mm");
        Qt.callLater(() => root.applying = false);
    }

    onEnabledChanged: {
        if (!enabled || !fileLoaded)
            return;
        if (fileExists)
            apply();
        else
            share();
    }

    onSnapshotChanged: {
        if (enabled && !applying)
            write.restart();
    }

    Timer {
        id: write

        interval: 1000
        onTriggered: {
            if (root.enabled && !root.applying && root.fileLoaded && file.text() !== root.snapshot)
                file.setText(root.snapshot);
        }
    }

    FileView {
        id: file

        path: Quickshell.shellPath("config/shared.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.fileLoaded = true;
            root.fileExists = true;
            // Reçu d'une autre machine (git pull), ou premier chargement
            if (root.enabled && text() !== root.snapshot)
                root.apply();
        }
        onLoadFailed: {
            root.fileLoaded = true;
            root.fileExists = false;
            if (root.enabled)
                root.share();
        }
        onSaved: {
            root.fileExists = true;
            root.lastSync = Qt.formatTime(new Date(), "HH:mm");
        }
    }
}
