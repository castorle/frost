pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services
import qs.theme

// Fichiers synchronisés pas encore utilisables : Syncthing absent, arrêté, ou qui ne
// répond pas à frost. Une carte qui dit quoi faire, avec le bouton qui le fait.
Rectangle {
    id: root

    readonly property string mode: Syncthing.ready ? "" : Syncthing.daemon
    readonly property string command: "sudo pacman -S syncthing"

    Layout.fillWidth: true
    visible: mode !== ""
    implicitHeight: body.implicitHeight + 28
    radius: Theme.tileRadius + 2
    color: Theme.soft
    border.width: 1
    border.color: Theme.line

    ColumnLayout {
        id: body

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 14
        }
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Icon {
                name: root.mode === "nokey" ? "triangle-alert" : "folder-sync"
                size: 20
                color: Theme.accentText
            }

            StyledText {
                Layout.fillWidth: true
                text: ({
                        probing: "Recherche de Syncthing…",
                        absent: "Syncthing n'est pas installé",
                        stopped: "Syncthing est arrêté",
                        nokey: "Syncthing ne répond pas à frost"
                    })[root.mode] ?? ""
                font.weight: Font.Bold
                wrapMode: Text.Wrap
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: text !== ""
            text: ({
                    absent: "Syncthing synchronise des dossiers entre tes machines, sans serveur ni compte ; frost l'affiche et le pilote. Installe-le dans un terminal (ton mot de passe est demandé), ou relance install.sh et choisis l'étape facultative « Synchro de fichiers ». Fais-le sur chaque machine.",
                    stopped: "Le service de l'utilisateur syncthing.service ne tourne pas : rien n'est synchronisé.",
                    nokey: "La clé d'API de Syncthing (dans son config.xml) est illisible ou refusée. Nouvel essai automatique ; l'interface web reste accessible."
                })[root.mode] ?? ""
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }

        // Commande d'installation, à copier
        Rectangle {
            Layout.fillWidth: true
            visible: root.mode === "absent"
            implicitHeight: 38
            radius: 10
            color: Theme.soft
            border.width: 1
            border.color: Theme.line

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 4
                }
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    text: root.command
                    font.family: Theme.fontMono
                    elide: Text.ElideRight
                }

                TextButton {
                    icon: "copy"
                    text: "Copier"
                    onClicked: {
                        Quickshell.execDetached(["wl-copy", "--", root.command]);
                        Feedback.toast("Commande copiée", "copy");
                    }
                }
            }
        }

        SettingRow {
            visible: root.mode === "stopped"
            title: "Démarrer à l'ouverture de session"
            description: "Syncthing tourne alors en arrière-plan dès la connexion"

            Switch {
                checked: Syncthing.autostart
                onToggled: Syncthing.setAutostart(!Syncthing.autostart)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.mode !== "probing"
            spacing: 6

            TextButton {
                visible: root.mode === "stopped"
                primary: true
                icon: "power"
                text: "Démarrer"
                onClicked: Syncthing.start()
            }

            TextButton {
                visible: root.mode === "nokey"
                icon: "globe"
                text: "Ouvrir l'interface web"
                onClicked: Syncthing.openWebUi()
            }

            Item {
                Layout.fillWidth: true
            }

            TextButton {
                icon: "refresh-cw"
                text: "Vérifier"
                onClicked: {
                    Syncthing.retries = 0;
                    Syncthing.probe();
                }
            }
        }
    }
}
