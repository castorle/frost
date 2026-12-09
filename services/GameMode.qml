pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Mode jeu automatique : un jeu (Steam, gamescope, Minecraft…) en plein écran sur le
// workspace affiché. Ne pas déranger et veille suspendue viennent déjà du plein écran
// (Idle.fullscreen) ; le mode jeu coupe en plus le flou et les animations d'Hyprland
// (Design.qml) et le visualiseur, puis résume, à la fermeture du jeu, les notifications
// reçues pendant la partie. Sortir du jeu (Alt + Tab) ne termine pas la partie.
Singleton {
    id: root

    readonly property bool enabled: Config.state.gameModeAuto
    readonly property var gamePattern: /^(steam_app_\d+|gamescope|.*[Mm]inecraft.*|[Ll]unar ?[Cc]lient|com\.lunarclient\..*|org\.prismlauncher\..*)$/
    // Classe de la fenêtre active, tenue à jour par les événements d'Hyprland
    property string activeClass: ""
    readonly property bool active: enabled && Idle.fullscreen && gamePattern.test(activeClass)

    // Partie en cours : commence au premier passage en mode jeu, finit à la fermeture du jeu
    property bool session: false
    property int receivedAtStart: 0

    onActiveChanged: {
        if (active && !session) {
            session = true;
            receivedAtStart = Notifs.received;
        }
    }

    function endSession(): void {
        session = false;
        const n = Notifs.received - receivedAtStart;
        Feedback.toast(n > 0 ? `Partie terminée · ${n} notification${n > 1 ? "s" : ""}` : "Partie terminée", "gamepad-2");
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            // activewindow>>classe,titre
            if (event.name === "activewindow")
                root.activeClass = event.parse(2)[0];
            else if (event.name === "closewindow" && root.session)
                gameCheck.running = true;
        }
    }

    // État initial (shell relancé pendant une partie)
    Process {
        running: true
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.activeClass = JSON.parse(text).class ?? "";
                } catch (e) {
                    root.activeClass = "";
                }
            }
        }
    }

    // Une fenêtre se ferme pendant une partie : le jeu est-il encore ouvert ?
    Process {
        id: gameCheck

        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (!JSON.parse(text).some(c => root.gamePattern.test(c.class)))
                        root.endSession();
                } catch (e) {}
            }
        }
    }
}
