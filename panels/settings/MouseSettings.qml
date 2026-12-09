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

// Paramètres → Appareils → Souris et pavé tactile (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    Component.onCompleted: Prefs.scanDevices()

    SettingsCard {
        title: "Souris"

        SettingRow {
            title: "Vitesse du pointeur"

            ValueSlider {
                from: -1
                to: 1
                step: 0.05
                value: root.s.mouseSensitivity
                format: v => v > 0 ? `+${v.toFixed(2)}` : v.toFixed(2)
                onMoved: v => root.s.mouseSensitivity = v
            }
        }

        SettingRow {
            title: "Accélération"
            description: "Aucune : le pointeur suit exactement la main (jeux)"

            Segmented {
                Layout.preferredWidth: 220
                model: [{ id: "adaptive", label: "Adaptative" }, { id: "flat", label: "Aucune" }]
                current: root.s.mouseAccel
                onSelected: id => root.s.mouseAccel = id
            }
        }

        SettingRow {
            title: "Défilement naturel"
            description: "Le contenu suit le sens de la molette, comme sur un écran tactile"

            Switch {
                checked: root.s.mouseNatural
                onToggled: root.s.mouseNatural = !root.s.mouseNatural
            }
        }
    }

    SettingsCard {
        visible: Prefs.hasTouchpad
        title: "Pavé tactile"

        SettingRow {
            title: "Taper pour cliquer"

            Switch {
                checked: root.s.touchpadTap
                onToggled: root.s.touchpadTap = !root.s.touchpadTap
            }
        }

        SettingRow {
            title: "Défilement naturel"

            Switch {
                checked: root.s.touchpadNatural
                onToggled: root.s.touchpadNatural = !root.s.touchpadNatural
            }
        }

        SettingRow {
            title: "Vitesse de défilement"

            ValueSlider {
                from: 0.2
                to: 2
                step: 0.05
                value: root.s.touchpadScroll
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => root.s.touchpadScroll = v
            }
        }

        SettingRow {
            title: "Désactiver pendant la frappe"

            Switch {
                checked: root.s.touchpadDwt
                onToggled: root.s.touchpadDwt = !root.s.touchpadDwt
            }
        }

        SettingRow {
            title: "Couper quand une souris est branchée"
            description: Prefs.mice.length > 0 ? `Souris détectée : ${Prefs.mice.join(", ")}` : "Aucune souris détectée"

            Switch {
                checked: root.s.touchpadAutoOff
                onToggled: root.s.touchpadAutoOff = !root.s.touchpadAutoOff
            }
        }
    }

    SettingsCard {
        title: "Coins actifs"
        description: "La souris poussée dans un coin de l'écran lance une action (pas en plein écran)."

        Repeater {
            model: HotCorners.corners

            delegate: ChoiceChips {
                id: hotCorner

                required property var modelData

                title: modelData.label
                model: HotCorners.actions
                current: HotCorners.actionOf(modelData.id)
                onSelected: id => HotCorners.set(hotCorner.modelData.id, id)
            }
        }
    }
}
