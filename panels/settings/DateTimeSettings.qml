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

// Paramètres → Outils → Date, heure et météo (sorti de panels/Settings.qml).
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
        title: "Horloge et calendrier"

        Repeater {
            model: [
                { key: "clock24", title: "Format 24 h", description: "Sinon 12 h (AM / PM), aussi sur l'écran de verrouillage" },
                { key: "clockSeconds", title: "Secondes", description: "Dans la barre" }
            ]

            delegate: SettingRow {
                id: clockToggle

                required property var modelData

                title: modelData.title
                description: modelData.description

                Switch {
                    checked: root.s[clockToggle.modelData.key]
                    onToggled: root.s[clockToggle.modelData.key] = !root.s[clockToggle.modelData.key]
                }
            }
        }

        SettingRow {
            title: "Premier jour de la semaine"
            description: "Dans le calendrier de l'îlot"

            Segmented {
                Layout.preferredWidth: 220
                model: [{ id: 1, label: "Lundi" }, { id: 0, label: "Dimanche" }]
                current: root.s.weekStart
                onSelected: id => root.s.weekStart = id
            }
        }

        SettingRow {
            title: "Emplois du temps"
            description: Events.calendars.length === 0 ? "Aucun agenda" : `${Events.calendars.length} agenda${Events.calendars.length > 1 ? "s" : ""} dans l'îlot`

            TextButton {
                icon: "calendar"
                text: "Gérer…"
                onClicked: root.go("calendars")
            }
        }
    }

    SettingsCard {
        title: "Météo"

        SettingRow {
            title: "Ville"
            description: Weather.enabled ? Weather.label || "Position réglée" : "Aucune : la météo est masquée"

            TextButton {
                visible: Weather.enabled
                icon: "x"
                text: "Retirer"
                onClicked: Weather.clearPlace()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: 4
            spacing: 2

            InputField {
                id: citySearch

                Layout.fillWidth: true
                placeholder: Weather.enabled ? "Changer de ville…" : "Chercher une ville…"
                onTextChanged: searchDelay.restart()
                onAccepted: Weather.search(text)

                Timer {
                    id: searchDelay

                    interval: 400
                    onTriggered: Weather.search(citySearch.text)
                }
            }

            Repeater {
                model: citySearch.text.trim().length >= 2 ? Weather.places : []

                delegate: ListRow {
                    required property var modelData

                    Layout.fillWidth: true
                    icon: "globe"
                    title: modelData.label
                    subtitle: modelData.detail
                    onClicked: {
                        Weather.setPlace(modelData);
                        citySearch.text = "";
                    }
                }
            }

            Hint {
                Layout.leftMargin: 4
                Layout.topMargin: 4
                visible: citySearch.text.trim().length >= 2 && !Weather.searching && Weather.places.length === 0
                text: "Aucune ville trouvée"
            }
        }

        SettingRow {
            title: "Unités"

            Segmented {
                Layout.preferredWidth: 240
                model: [{ id: "metric", label: "°C, km/h" }, { id: "imperial", label: "°F, mph" }]
                current: root.s.weatherUnits
                onSelected: id => root.s.weatherUnits = id
            }
        }
    }
}
