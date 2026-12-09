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

// Paramètres → Personnalisation → Verre et animations (sorti de panels/Settings.qml).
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
        title: "Verre dépoli"

        SettingRow {
            title: "Opacité de la barre"
            description: root.s.blobSurface ? "Barre, îlot et panneaux qui en sortent" : "Plus bas : la barre laisse davantage voir le flou"

            ValueSlider {
                from: 0.2
                to: 0.95
                value: root.s.barOpacity
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Design.set("barOpacity", v)
            }
        }

        SettingRow {
            title: "Opacité des panneaux"
            description: root.s.blobSurface ? "Launcher, Alt + Tab, paramètres, panneaux en plein écran" : "Centre de contrôle, menus, launcher, Alt + Tab"

            ValueSlider {
                from: 0.3
                to: 0.98
                value: root.s.panelOpacity
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Design.set("panelOpacity", v)
            }
        }

        SettingRow {
            title: "Transparence des applis"
            description: "Terminal, Discord, VSCodium, Obsidian, Spotify, fichiers"

            ValueSlider {
                from: 0
                to: 0.3
                value: root.s.appTransparency
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Design.set("appTransparency", v)
            }
        }

        SettingRow {
            title: "Reflet"
            description: "Dégradé lumineux en haut des surfaces"

            ValueSlider {
                from: 0
                to: 2
                step: 0.05
                value: root.s.glassSheen
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Design.set("glassSheen", v)
            }
        }

        SettingRow {
            title: "Liseré lumineux"
            description: "Fine ligne claire sur le bord supérieur"

            Switch {
                checked: root.s.glassEdge
                onToggled: Design.set("glassEdge", !root.s.glassEdge)
            }
        }

        SettingRow {
            title: "Ombres"

            Switch {
                checked: root.s.shadows
                onToggled: Design.set("shadows", !root.s.shadows)
            }
        }

        SettingRow {
            title: "Ombre de la surface"
            description: "Sous la barre et les panneaux attachés. Sur cette machine seulement ; Auto la coupe sur un portable (GPU intégré)"
            opacity: root.s.shadows && root.s.blobSurface ? 1 : 0.5

            Segmented {
                Layout.preferredWidth: 240
                model: [{ id: "auto", label: "Auto" }, { id: "on", label: "Oui" }, { id: "off", label: "Non" }]
                current: root.s.surfaceShadow
                onSelected: id => root.s.surfaceShadow = id
            }
        }
    }

    SettingsCard {
        title: "Formes"

        SettingRow {
            title: "Surface d'un seul tenant"
            description: "Panneaux et îlot sortent de la barre, raccordés par des arrondis inversés"

            Switch {
                checked: root.s.blobSurface
                onToggled: Design.set("blobSurface", !root.s.blobSurface)
            }
        }

        SettingRow {
            title: "Coins du bas de l'écran"
            description: "Arrondis inversés en bas, comme un cadre invisible autour de l'écran"
            opacity: root.s.blobSurface ? 1 : 0.5

            Switch {
                checked: root.s.frameBottomCorners
                onToggled: Design.set("frameBottomCorners", !root.s.frameBottomCorners)
            }
        }

        SettingRow {
            title: "Arrondi des panneaux"
            description: "Les tuiles, boutons et le launcher suivent"

            ValueSlider {
                from: 4
                to: 28
                step: 1
                value: root.s.panelRadius
                format: v => `${v} px`
                onMoved: v => Design.set("panelRadius", v)
            }
        }
    }

    SettingsCard {
        title: "Animations"

        SettingRow {
            title: "Animations"
            description: "Désactivées : panneaux et menus s'ouvrent instantanément"

            Switch {
                checked: root.s.animations
                onToggled: Design.set("animations", !root.s.animations)
            }
        }

        SettingRow {
            title: "Durée des transitions"
            description: "Ouverture des panneaux, survols, sélections"
            opacity: root.s.animations ? 1 : 0.5

            ValueSlider {
                from: 0.5
                to: 2
                step: 0.05
                value: root.s.animSpeed
                format: v => `${Math.round(200 * v)} ms`
                onMoved: v => Design.set("animSpeed", v)
            }
        }
    }
}
