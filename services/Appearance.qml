pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// Apparence (SPEC §9) : thème (Auto = couleurs tirées du fond par matugen, ou accent
// fixe) et mode sombre / clair, propagés aux applications :
// - gsettings color-scheme (GTK, libadwaita, portail) ;
// - matugen avec la config de frost (matugen/config.toml) : GTK 3 / 4 et kitty
//   (rechargé à chaud), en une seule exécution qui donne aussi l'accent du shell.
// Non couvert : les applis Qt suivent le thème de KDE, partagé avec Plasma.
Singleton {
    id: root

    readonly property bool dark: Config.state.dark
    readonly property string theme: Config.state.theme

    function setTheme(name: string): void {
        Config.state.theme = name;
        applyColors();
    }

    function setDark(value: bool): void {
        Config.state.dark = value;
        Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", value ? "prefer-dark" : "prefer-light"]);
        applyColors();
    }

    // Raccourci : bascule à la main, quitte le mode automatique
    function toggleDark(): void {
        Config.state.darkAuto = false;
        setDark(!dark);
    }

    // Clair le jour, sombre la nuit (Sun.qml)
    function setDarkAuto(value: bool): void {
        Config.state.darkAuto = value;
        if (value && dark !== Sun.night)
            setDark(Sun.night);
    }

    Connections {
        target: Sun

        function onNightChanged(): void {
            if (Config.state.darkAuto && root.dark !== Sun.night)
                root.setDark(Sun.night);
        }
    }

    // Regroupe les changements rapprochés (thème + mode, glissement dans le sélecteur)
    function applyColors(): void {
        pending.restart();
    }

    function runMatugen(): void {
        if (matugen.running) {
            pending.restart();
            return;
        }
        let source;
        if (theme === "auto") {
            if (Wallpaper.current === "")
                return;
            source = ["image", Wallpaper.current, "--prefer", "saturation"];
        } else {
            source = ["color", "hex", (Theme.accents[theme] ?? Theme.accents.mint).accent];
        }
        matugen.command = ["sh", "-c", "mkdir -p \"$HOME/.local/state/frost\" && exec matugen \"$@\"", "sh", ...source, "-c", Quickshell.shellPath("matugen/config.toml"), "-m", dark ? "dark" : "light", "-j", "hex"];
        matugen.running = true;
    }

    Timer {
        id: pending

        interval: 250
        onTriggered: root.runMatugen()
    }

    Process {
        id: matugen

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text).colors;
                    // Accent du shell en thème Auto : primary (sombre) pour l'accent,
                    // primary_fixed et primary (clair) pour le texte d'accent
                    if (root.theme === "auto")
                        colorsFile.setText(JSON.stringify({
                            accent: c.primary.dark.color,
                            textDark: c.primary_fixed.dark.color,
                            textLight: c.primary.light.color
                        }));
                    // Applis qui ne relisent pas leurs couleurs seules (kitty, Obsidian…).
                    // Pas de post_hook matugen : lancé par Process, matugen quitte avant
                    // d'avoir exécuté tous ses post_hook.
                    Quickshell.execDetached(["sh", Quickshell.shellPath("tools/apply-app-themes.sh"), String(Config.state.appTransparency), c.primary.dark.color, root.dark ? "dark" : "light"]);
                } catch (e) {
                    console.warn("frost: matugen a échoué, couleurs inchangées");
                }
            }
        }
    }

    FileView {
        id: colorsFile

        path: Quickshell.statePath("colors.json")
        printErrors: false
    }

    // Au démarrage : couleurs du shell et des applis alignées sur l'état enregistré
    Timer {
        running: Config.ready && (root.theme !== "auto" || Wallpaper.current !== "")
        interval: 500
        onTriggered: {
            // Mode automatique : jour ou nuit a pu changer pendant que le shell était arrêté
            if (Config.state.darkAuto && root.dark !== Sun.night)
                root.setDark(Sun.night);
            else
                root.applyColors();
        }
    }
}
