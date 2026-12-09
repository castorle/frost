pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.launcher
import qs.panels.controlcenter
import qs.services
import qs.theme

// Paramètres → Personnalisation → Barre (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    SettingsCard {
        title: "Barre"

        SettingRow {
            title: "Hauteur de la barre"

            ValueSlider {
                from: 28
                to: 44
                step: 1
                value: root.s.barHeight
                format: v => `${v} px`
                onMoved: v => Design.set("barHeight", v)
            }
        }

        SettingRow {
            title: "Workspaces affichés"
            description: "Les raccourcis Super + & … - couvrent les six premiers"

            ValueSlider {
                from: 4
                to: 10
                step: 1
                value: root.s.workspaceCount
                format: v => `${v}`
                onMoved: v => Design.set("workspaceCount", v)
            }
        }

        SettingRow {
            title: "Icône du lanceur"

            Repeater {
                model: Design.launcherIcons

                delegate: MouseArea {
                    id: choice

                    required property var modelData
                    readonly property bool selected: root.s.launcherIcon === modelData.id

                    implicitWidth: 40
                    implicitHeight: 34
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Design.set("launcherIcon", modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: choice.selected ? Theme.accentSoft : choice.containsMouse ? Theme.hover : Theme.soft
                        border.width: 1
                        border.color: choice.selected ? Theme.accentLine : Theme.line
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: choice.modelData.id
                        color: choice.selected ? Theme.accentText : Theme.fg2
                    }
                }
            }
        }
    }

    SettingsCard {
        title: "Éléments affichés"

        Repeater {
            model: [
                { key: "showMedia", title: "Média en cours de lecture", description: "Titre et artiste au centre de la barre" },
                { key: "showWeather", title: "Météo dans la barre", description: "Icône et température (ville : Date, heure et météo)" },
                { key: "showKeyboard", title: "Disposition clavier", description: "FR / US" },
                { key: "showTray", title: "Zone de notification", description: "Icônes des applications (Discord, Steam…)" },
                { key: "showSyncthing", title: "Alertes de synchro de fichiers", description: "Seulement si une erreur, un conflit ou une invitation attend" }
            ]

            delegate: SettingRow {
                id: toggle

                required property var modelData

                title: modelData.title
                description: modelData.description

                Switch {
                    checked: root.s[toggle.modelData.key]
                    onToggled: Design.set(toggle.modelData.key, !root.s[toggle.modelData.key])
                }
            }
        }
    }
}
