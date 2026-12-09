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

// Paramètres → Bureau → Notifications (sorti de panels/Settings.qml).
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
        SettingRow {
            title: "Ne pas déranger"
            description: Notifs.dndReason !== "" ? `Activé automatiquement : ${Notifs.dndReason}` : "Masque les popups (les critiques passent quand même)"

            Switch {
                checked: Notifs.dnd
                onToggled: Notifs.toggleDnd()
            }
        }

        SettingRow {
            title: "Historique des notifications"
            description: Notifs.count === 0 ? "Aucune notification" : `${Notifs.count} notification${Notifs.count > 1 ? "s" : ""}`

            TextButton {
                enabled: Notifs.count > 0
                icon: "trash-2"
                text: "Tout effacer"
                onClicked: Notifs.clearAll()
            }
        }
    }

    SettingsCard {
        title: "Popups"

        SettingRow {
            title: "Position"

            Segmented {
                Layout.preferredWidth: 340
                model: [{ id: "top-left", label: "↖ Haut" }, { id: "top-right", label: "Haut ↗" }, { id: "bottom-left", label: "↙ Bas" }, { id: "bottom-right", label: "Bas ↘" }]
                current: root.s.notifPosition
                onSelected: id => root.s.notifPosition = id
            }
        }

        SettingRow {
            title: "Durée"
            description: "Quand l'appli n'en demande pas ; les critiques restent affichées"

            Segmented {
                Layout.preferredWidth: 260
                model: [3, 5, 8, 12].map(v => ({ id: v * 1000, label: `${v} s` }))
                current: root.s.notifTimeout
                onSelected: id => root.s.notifTimeout = id
            }
        }
    }

    SettingsCard {
        title: "Par appli"
        description: root.s.notifApps.length === 0 ? "Les applis apparaissent ici après leur première notification." : "Silencieuse : dans l'historique seulement, sans popup ni son. Bloquée : ignorée. Les notifications critiques passent toujours."

        Repeater {
            model: root.s.notifApps.slice().sort((a, b) => a.localeCompare(b, "fr"))

            delegate: SettingRow {
                id: appRule

                required property string modelData

                title: modelData

                Segmented {
                    Layout.preferredWidth: 280
                    Layout.maximumWidth: 280
                    model: [{ id: "", label: "Normale" }, { id: "silent", label: "Silencieuse" }, { id: "block", label: "Bloquée" }]
                    current: Notifs.ruleOf(appRule.modelData)
                    onSelected: id => Notifs.setRule(appRule.modelData, id)
                }
            }
        }
    }

    SettingsCard {
        title: "Jeux"

        SettingRow {
            title: "Mode jeu automatique"
            description: GameMode.session ? "Partie en cours" : "Jeu en plein écran : ne pas déranger, veille suspendue, flou et animations coupés, résumé des notifications à la fin"

            Switch {
                checked: root.s.gameModeAuto
                onToggled: root.s.gameModeAuto = !root.s.gameModeAuto
            }
        }
    }
}
