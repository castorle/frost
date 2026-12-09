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

// Paramètres → Outils → Presse-papier (sorti de panels/Settings.qml).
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
            title: "Historique"
            description: root.s.clipHistory ? "Les copies sont gardées, retrouvables avec Super + V" : "Rien n'est enregistré"

            Switch {
                checked: root.s.clipHistory
                onToggled: root.s.clipHistory = !root.s.clipHistory
            }
        }

        SettingRow {
            title: "Éléments gardés"
            description: "Les plus anciens sont oubliés au-delà"
            opacity: root.s.clipHistory ? 1 : 0.5

            Segmented {
                Layout.preferredWidth: 260
                model: [50, 100, 250, 750].map(v => ({ id: v, label: `${v}` }))
                current: root.s.clipMax
                onSelected: id => root.s.clipMax = id
            }
        }

        SettingRow {
            id: wipeRow

            property bool confirming: false

            title: "Vider l'historique"
            description: Clipboard.entries.length === 0 ? "Historique vide" : `${Clipboard.entries.length} élément${Clipboard.entries.length > 1 ? "s" : ""}`

            TextButton {
                visible: wipeRow.confirming
                text: "Annuler"
                onClicked: wipeRow.confirming = false
            }

            // Deux clics : rien n'est effacé par erreur
            TextButton {
                enabled: Clipboard.entries.length > 0
                danger: true
                icon: "trash-2"
                text: wipeRow.confirming ? "Confirmer" : "Tout effacer"
                onClicked: {
                    if (wipeRow.confirming)
                        Clipboard.wipe();
                    wipeRow.confirming = !wipeRow.confirming;
                }
            }
        }
    }

    Component.onCompleted: Clipboard.refresh()
}
