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

// Paramètres → Outils → Capture (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    CapturePage {
        Layout.fillWidth: true
        embedded: true
    }

    SettingsCard {
        title: "Enregistrement d'écran"

        RecordPage {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            embedded: true
        }
    }

    SettingsCard {
        title: "Réglages des captures"

        SettingRow {
            title: "Format"
            description: "JPG : fichiers plus légers, PNG : sans perte"

            Segmented {
                Layout.preferredWidth: 180
                model: [{ id: "png", label: "PNG" }, { id: "jpg", label: "JPG" }]
                current: root.s.captureFormat
                onSelected: id => root.s.captureFormat = id
            }
        }

        SettingRow {
            title: "Copier dans le presse-papier"

            Switch {
                checked: root.s.captureCopy
                onToggled: root.s.captureCopy = !root.s.captureCopy
            }
        }

        FolderRow {
            title: "Dossier des captures"
            key: "captureDir"
            current: Capture.dir
        }
    }

    SettingsCard {
        title: "Réglages des enregistrements"

        SettingRow {
            title: "Images par seconde"

            Segmented {
                Layout.preferredWidth: 180
                model: [{ id: 30, label: "30" }, { id: 60, label: "60" }]
                current: root.s.recordFps
                onSelected: id => root.s.recordFps = id
            }
        }

        SettingRow {
            title: "Qualité"
            description: "Plus haute : fichiers plus lourds"

            Segmented {
                Layout.preferredWidth: 300
                model: [{ id: "medium", label: "Moyenne" }, { id: "high", label: "Haute" }, { id: "very_high", label: "Très haute" }, { id: "ultra", label: "Ultra" }]
                current: root.s.recordQuality
                onSelected: id => root.s.recordQuality = id
            }
        }

        SettingRow {
            title: "Afficher le curseur"

            Switch {
                checked: root.s.recordCursor
                onToggled: root.s.recordCursor = !root.s.recordCursor
            }
        }

        FolderRow {
            title: "Dossier des enregistrements"
            key: "recordDir"
            current: Recorder.dir
        }
    }
}
