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

// Paramètres → Appareils → Écran (sorti de panels/Settings.qml).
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
        title: "Luminosité et couleur"

        SettingRow {
            title: "Luminosité"
            description: Brightness.available ? "Rétroéclairage (brightnessctl)" : "Écran externe : pas de contrôle logiciel sans ddcutil (DDC/CI)"

            ValueSlider {
                visible: Brightness.available
                from: 0.05
                to: 1
                value: Brightness.value
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Brightness.set(v, false)
            }
        }

        SettingRow {
            title: "Veilleuse"
            description: NightLight.auto ? `Automatique : ${NightLight.enabled ? "allumée" : "éteinte"}` : "Lumière plus chaude le soir (hyprsunset)"

            Switch {
                checked: NightLight.enabled
                onToggled: NightLight.toggle()
            }
        }

        SettingRow {
            title: "Veilleuse automatique"
            description: `Du coucher au lever du soleil (${Sun.format(Sun.sunset)} → ${Sun.format(Sun.sunrise)}${Sun.fromWeather ? "" : ", horaires par défaut"})`

            Switch {
                checked: NightLight.auto
                onToggled: NightLight.setAuto(!NightLight.auto)
            }
        }

        SettingRow {
            title: "Température"
            opacity: NightLight.enabled ? 1 : 0.5

            ValueSlider {
                from: 2500
                to: 6000
                step: 100
                value: NightLight.temperature
                format: v => `${v} K`
                onMoved: v => NightLight.setTemperature(v)
            }
        }

        SettingRow {
            title: "Assombrir la nuit"
            description: "Baisse la luminosité perçue avec la veilleuse, sur tous les écrans (gamma)"
            opacity: NightLight.enabled ? 1 : 0.5

            ValueSlider {
                from: 60
                to: 100
                step: 5
                value: root.s.nightLightDim
                format: v => v >= 100 ? "Non" : `${v} %`
                onMoved: v => root.s.nightLightDim = Math.round(v)
            }
        }

        SettingRow {
            title: "Transition"
            description: NightLight.transitioning ? `En cours : ${Math.round(NightLight.autoLevel * 100)} %` : "Passage progressif, centré sur le coucher du soleil ; deux fois plus court le matin"
            opacity: NightLight.auto ? 1 : 0.5

            Segmented {
                Layout.preferredWidth: 300
                model: [{ id: 0, label: "Immédiate" }, { id: 30, label: "30 min" }, { id: 60, label: "1 h" }, { id: 120, label: "2 h" }]
                current: root.s.nightLightFade
                onSelected: id => root.s.nightLightFade = id
            }
        }
    }

    // Une carte par écran branché
    Repeater {
        model: Prefs.monitors

        delegate: SettingsCard {
            id: mon

            required property var modelData
            readonly property string key: Prefs.keyOf(modelData)
            readonly property string res: `${modelData.width}x${modelData.height}`
            readonly property bool trying: Prefs.pending?.key === key
            readonly property bool custom: root.s.monitors[key] !== undefined

            title: mon.modelData.model || mon.modelData.name
            actions: TextButton {
                visible: mon.custom && !mon.trying
                icon: "rotate-ccw"
                text: "Par défaut"
                implicitHeight: 26
                onClicked: Prefs.resetMonitor(mon.modelData)
            }

            // Nouveau mode : gardé seulement si confirmé
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: mon.trying
                implicitHeight: confirmRow.implicitHeight + 16
                radius: 12
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentLine

                SettingRow {
                    id: confirmRow

                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 8
                    }
                    title: "Garder ce mode d'affichage ?"
                    description: `Retour à l'ancien dans ${Prefs.countdown} s`

                    TextButton {
                        text: "Annuler"
                        onClicked: Prefs.revert()
                    }

                    TextButton {
                        primary: true
                        icon: "check"
                        text: "Garder"
                        onClicked: Prefs.keep()
                    }
                }
            }

            ChoiceChips {
                title: "Résolution"
                // Petites résolutions masquées, sauf si c'est l'actuelle
                model: Prefs.resolutionsOf(mon.modelData).filter(r => parseInt(r) >= 1280 || r === mon.res).map(r => ({ id: r, label: r.replace("x", " × ") }))
                current: mon.res
                onSelected: id => {
                    if (id !== mon.res)
                        Prefs.tryMode(mon.modelData, `${id}@${Prefs.ratesOf(mon.modelData, id)[0]}`);
                }
            }

            SettingRow {
                title: "Fréquence"

                Segmented {
                    model: Prefs.ratesOf(mon.modelData, mon.res).map(r => ({ id: r, label: `${Number(r) % 1 === 0 ? Number(r) : Number(r).toFixed(2)} Hz` }))
                    current: Number(mon.modelData.refreshRate).toFixed(2)
                    onSelected: id => {
                        if (id !== Number(mon.modelData.refreshRate).toFixed(2))
                            Prefs.tryMode(mon.modelData, `${mon.res}@${id}`);
                    }
                }
            }

            SettingRow {
                title: "Échelle"
                description: "Agrandit tout (écrans haute définition)"

                Segmented {
                    Layout.preferredWidth: 360
                    model: Prefs.scales.map(v => ({ id: v, label: `${v * 100} %` }))
                    current: Prefs.scales.reduce((a, b) => Math.abs(b - mon.modelData.scale) < Math.abs(a - mon.modelData.scale) ? b : a)
                    onSelected: id => Prefs.setScale(mon.modelData, id)
                }
            }
        }
    }

    SettingsCard {
        title: "Jeux"

        SettingRow {
            title: "Fréquence variable (VRR)"
            description: "FreeSync / G-Sync : jeux plus fluides, si l'écran le gère"

            Segmented {
                Layout.preferredWidth: 320
                model: [{ id: 0, label: "Coupée" }, { id: 2, label: "Plein écran" }, { id: 1, label: "Toujours" }]
                current: root.s.vrr
                onSelected: id => root.s.vrr = id
            }
        }
    }

    Component.onCompleted: Prefs.refreshMonitors()
}
