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

// Paramètres → Appareils → Son (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    AudioPage {
        Layout.fillWidth: true
        embedded: true
    }

    SettingsCard {
        title: "Sons d'interface"
        description: "Petits sons discrets (thème freedesktop)"

        SettingRow {
            title: "Sons d'interface"

            TextButton {
                visible: root.s.sounds
                icon: "play"
                text: "Tester"
                onClicked: Sounds.play("test")
            }

            Switch {
                checked: root.s.sounds
                onToggled: root.s.sounds = !root.s.sounds
            }
        }

        SettingRow {
            visible: root.s.sounds
            title: "Volume"

            ValueSlider {
                from: 0.1
                to: 1
                step: 0.05
                value: root.s.soundVolume
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => root.s.soundVolume = v
            }
        }

        Repeater {
            model: root.s.sounds ? [
                { key: "soundNotif", title: "Notifications", description: "Pas en Ne pas déranger ni pour les applis silencieuses" },
                { key: "soundCapture", title: "Captures d'écran", description: "" },
                { key: "soundVolumeKeys", title: "Changement de volume", description: "" },
                { key: "soundDevices", title: "Branchement d'un appareil USB", description: "" }
            ] : []

            delegate: SettingRow {
                id: soundToggle

                required property var modelData

                title: modelData.title
                description: modelData.description

                Switch {
                    checked: root.s[soundToggle.modelData.key]
                    onToggled: root.s[soundToggle.modelData.key] = !root.s[soundToggle.modelData.key]
                }
            }
        }
    }
}
