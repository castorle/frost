//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.bar
import qs.config
import qs.island
import qs.launcher
import qs.lock
import qs.overlays
import qs.panels
import qs.services
import qs.theme

ShellRoot {
    // Services sans interface permanente qui doivent démarrer avec le shell
    // (couleurs matugen, réglages de fenêtres Hyprland, agent polkit, réglages système,
    // délais de veille, limite de charge, temps d'écran, versions testées, surveillance
    // du presse-papier, fichiers synchronisés : alertes et notifications même sans icône)
    readonly property bool servicesStarted: Versions.tested !== null && Clipboard.history !== undefined && Appearance.theme !== "" && Design.defaults !== null && Auth.registered !== undefined && Prefs.stateDir !== "" && Idle.confPath !== "" && Battery.limit !== undefined && Sync.keys.length > 0 && Sounds.dir !== "" && ScreenTime.dir !== "" && Syncthing.daemon !== ""

    Connections {
        target: Config

        function onReadyChanged() {
            if (!Config.ready)
                return;
            const p = `${Config.machine}${Config.machineDetected ? " (détecté)" : ""}`;
            console.info(`frost: profil ${p}, modes=${Config.modes}, batterie=${Config.hasBattery}, luminosité=${Config.hasBrightness}, vr=${Config.vr}, météo=${Config.hasWeather}`);
            console.info(`frost: thème ${Theme.themeName}, ${Theme.dark ? "sombre" : "clair"}, accent ${Theme.accent}`);
        }
    }

    Variants {
        model: Quickshell.screens

        Background {}
    }

    Variants {
        model: Quickshell.screens

        Bar {}
    }

    Variants {
        model: HotCorners.active.length > 0 ? Quickshell.screens : []

        Corners {}
    }

    LazyLoader {
        active: Session.locked

        LockScreen {}
    }

    LazyLoader {
        active: Panels.launcherLoaded

        Launcher {}
    }

    LazyLoader {
        active: Panels.loaded("session")

        PowerMenu {}
    }

    LazyLoader {
        active: Panels.loaded("control")

        ControlCenter {}
    }

    // Îlot central : dashboard média, heure, météo (pilule au centre de la barre)
    LazyLoader {
        active: Panels.loaded("island")

        IslandWindow {}
    }

    LazyLoader {
        active: Island.osdLoaded

        VolumeOsd {}
    }

    LazyLoader {
        active: Panels.loaded("updates")

        UpdatesPanel {}
    }

    LazyLoader {
        active: Panels.loaded("settings")

        Settings {}
    }


    // Les popups se masquent quand le centre de contrôle (qui liste tout) est ouvert
    LazyLoader {
        active: Notifs.popupsLoaded

        NotificationPopups {}
    }

    LazyLoader {
        active: Auth.windowLoaded

        PolkitDialog {}
    }

    LazyLoader {
        active: Feedback.osdLoaded

        Osd {}
    }

    LazyLoader {
        active: Feedback.toastLoaded

        Toast {}
    }

    Ipc {}

    // Caféine, modes et plein écran : l'inhibiteur de veille est porté par le fond de la
    // barre (toujours affiché, contrairement au contenu masqué en plein écran)
    IdleInhibitor {
        window: Panels.surfaceFor(Panels.focusedScreen())
        enabled: Idle.inhibit
    }

    // Préchargé masqué : le sélecteur doit prendre le clavier avant le relâchement d'Alt
    LazyLoader {
        activeAsync: true

        WindowSwitcher {}
    }

    // Raccourcis globaux, inactifs si un autre shell Quickshell tourne (ii, ou une
    // seconde instance de frost) : Hyprland refuse un raccourci global déjà
    // déclaré et couperait la connexion du shell.
    Process {
        id: shellProbe

        property bool done: false
        property bool otherShell: false

        running: true
        command: ["sh", "-c", "pgrep -a -f '^(qs|quickshell)( |$)' | grep -vE ' (ipc|log|kill|list|msg)( |$)'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const others = text.split("\n").filter(l => l.trim() !== "" && parseInt(l) !== Quickshell.processId);
                shellProbe.otherShell = others.length > 0;
                shellProbe.done = true;
                if (shellProbe.otherShell)
                    console.info("frost: un autre shell Quickshell tourne, raccourcis globaux désactivés");
            }
        }
    }

    LazyLoader {
        active: shellProbe.done && !shellProbe.otherShell

        Shortcuts {}
    }

    // Préchauffage du launcher : liste des applis et chemins de leurs icônes résolus
    // après le démarrage (première ouverture ~265 ms → ~60 ms, mesuré), pas en jeu
    Timer {
        running: !GameMode.active
        interval: 3000
        onTriggered: {
            for (const e of DesktopEntries.applications.values)
                Quickshell.iconPath(e.icon, true);
        }
    }
}
