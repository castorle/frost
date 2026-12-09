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

// Paramètres → Bureau → Veille et verrouillage (sorti de panels/Settings.qml).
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
            title: "Caféine"
            description: "Empêche la mise en veille et le verrouillage automatique. Les délais sont aussi suspendus en plein écran (films, jeux) et dans les modes qui le demandent."

            Switch {
                checked: Idle.caffeine
                onToggled: Idle.toggleCaffeine()
            }
        }
    }

    Repeater {
        model: Config.hasBattery ? [{ title: "Sur secteur", suffix: "" }, { title: "Sur batterie", suffix: "Bat" }] : [{ title: "Délais", suffix: "" }]

        delegate: SettingsCard {
            id: power

            required property var modelData

            title: modelData.title

            Repeater {
                model: [
                    { key: "idleLock", title: "Verrouiller après" },
                    { key: "idleScreen", title: "Éteindre l'écran après" },
                    { key: "idleSuspend", title: "Mettre en veille après" }
                ]

                delegate: SettingRow {
                    id: delay

                    required property var modelData
                    readonly property string key: modelData.key + power.modelData.suffix
                    readonly property int seconds: root.s[key]

                    title: modelData.title

                    ValueSlider {
                        from: 0
                        to: Idle.choices.length - 1
                        step: 1
                        // Valeur hors liste (state.json édité) : la plus proche
                        value: {
                            const i = Idle.choices.indexOf(delay.seconds);
                            return i >= 0 ? i : Idle.choices.reduce((best, c, j) => c > 0 && Math.abs(c - delay.seconds) < Math.abs(Idle.choices[best] - delay.seconds) ? j : best, 0);
                        }
                        format: v => Idle.label(Idle.choices[v])
                        onMoved: v => root.s[delay.key] = Idle.choices[v]
                    }
                }
            }
        }
    }

    SettingsCard {
        title: "Écran de verrouillage"

        SettingRow {
            title: "Lecteur"
            description: "Titre en cours et commandes"

            Segmented {
                Layout.preferredWidth: 300
                model: [{ id: "full", label: "Complet" }, { id: "noart", label: "Sans pochette" }, { id: "off", label: "Masqué" }]
                current: root.s.lockMedia
                onSelected: id => root.s.lockMedia = id
            }
        }

        SettingRow {
            title: "Notifications sur l'écran verrouillé"
            description: "Le contenu n'est jamais affiché"

            Segmented {
                Layout.preferredWidth: 300
                model: [{ id: "apps", label: "Applis" }, { id: "count", label: "Nombre" }, { id: "off", label: "Rien" }]
                current: root.s.lockNotifs
                onSelected: id => root.s.lockNotifs = id
            }
        }
    }
}
