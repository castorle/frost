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

// Paramètres → Personnalisation → Fenêtres (sorti de panels/Settings.qml).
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
        title: "Comportement"

        SettingRow {
            title: "Focus"
            description: "Fenêtre active : celle sous la souris, ou celle cliquée"

            Segmented {
                Layout.preferredWidth: 260
                model: [{ id: "mouse", label: "Suit la souris" }, { id: "click", label: "Au clic" }]
                current: root.s.focusMode
                onSelected: id => root.s.focusMode = id
            }
        }

        SettingRow {
            title: "Disposition"
            description: root.s.layoutMode === "master" ? "Une grande fenêtre à gauche, les autres empilées à droite" : "Chaque nouvelle fenêtre partage la place de la fenêtre active"

            Segmented {
                Layout.preferredWidth: 260
                model: [{ id: "dwindle", label: "Spirale" }, { id: "master", label: "Maître + pile" }]
                current: root.s.layoutMode
                onSelected: id => root.s.layoutMode = id
            }
        }

        SettingRow {
            title: "Nouvelles fenêtres flottantes"
            description: "Sinon en tuile ; Super + Maj + Espace bascule une fenêtre"

            Switch {
                checked: root.s.floatDefault
                onToggled: root.s.floatDefault = !root.s.floatDefault
            }
        }
    }

    SettingsCard {
        title: "Apparence"
        description: "Appliqué en direct à Hyprland et réappliqué après chaque rechargement de sa config."

        Repeater {
            model: [
                { key: "windowRounding", title: "Arrondi des fenêtres", from: 0, to: 24, unit: "px" },
                { key: "gapsIn", title: "Espacement entre fenêtres", from: 0, to: 20, unit: "px" },
                { key: "gapsOut", title: "Marge autour des fenêtres", from: 0, to: 40, unit: "px" },
                { key: "borderSize", title: "Épaisseur de bordure", from: 0, to: 4, unit: "px" },
                { key: "blurSize", title: "Taille du flou", from: 2, to: 20, unit: "" },
                { key: "blurPasses", title: "Passes de flou", from: 1, to: 4, unit: "" }
            ]

            delegate: SettingRow {
                id: row

                required property var modelData

                title: modelData.title

                ValueSlider {
                    from: row.modelData.from
                    to: row.modelData.to
                    step: 1
                    value: root.s[row.modelData.key]
                    format: v => row.modelData.unit ? `${v} ${row.modelData.unit}` : `${v}`
                    onMoved: v => Design.set(row.modelData.key, v)
                }
            }
        }
    }
}
