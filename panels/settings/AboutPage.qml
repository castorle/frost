pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services
import qs.theme

// Paramètres → À propos : matériel, stockage, batterie et versions. Les informations
// sont lues (services/SystemInfo.qml) à l'ouverture de la page et par « Actualiser ».
ColumnLayout {
    id: root

    readonly property var info: SystemInfo
    readonly property bool portable: Config.machine === "portable"

    spacing: 22

    Component.onCompleted: SystemInfo.refresh()

    // Valeur à droite d'un rang : texte, sous-titre et barre facultatifs
    component Value: ColumnLayout {
        id: value

        property string text
        property string sub: ""
        property real fill: -1
        property bool alarm: false

        Layout.maximumWidth: 380
        spacing: 2

        StyledText {
            Layout.alignment: Qt.AlignRight
            Layout.maximumWidth: 380
            text: value.text
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
        }

        StyledText {
            Layout.alignment: Qt.AlignRight
            Layout.maximumWidth: 380
            visible: value.sub !== ""
            text: value.sub
            horizontalAlignment: Text.AlignRight
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        // Barre d'occupation fine
        Rectangle {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 3
            visible: value.fill >= 0
            implicitWidth: 180
            implicitHeight: 4
            radius: 2
            color: Theme.soft2

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, value.fill))
                height: parent.height
                radius: 2
                color: value.alarm ? Theme.danger : Theme.accent
            }
        }
    }

    component Chip: Rectangle {
        property alias text: label.text

        implicitWidth: label.implicitWidth + 18
        implicitHeight: 22
        radius: height / 2
        color: Theme.soft2

        StyledText {
            id: label

            anchors.centerIn: parent
            color: Theme.fg2
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
        }
    }

    // ── En-tête ─────────────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: head.implicitHeight + 32
        radius: Theme.tileRadius + 2
        color: Theme.soft
        border.width: 1
        border.color: Theme.line

        RowLayout {
            id: head

            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 16
                rightMargin: 14
            }
            spacing: 16

            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 64
                implicitHeight: 64
                radius: 18
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentLine

                Icon {
                    anchors.centerIn: parent
                    name: root.portable ? "laptop" : "monitor"
                    size: 28
                    color: Theme.accentText
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: root.info.hostName || (root.info.loading ? "Lecture…" : "Cette machine")
                    font.pixelSize: Theme.fontSizeLarge + 7
                    font.weight: Font.ExtraBold
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: [root.info.osName, root.info.kernel ? `noyau ${root.info.kernel}` : ""].filter(x => x).join(" · ")
                    color: Theme.muted
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 5
                    spacing: 6

                    Chip {
                        text: root.portable ? "Portable" : "PC fixe"
                    }

                    Chip {
                        visible: root.info.uptimeText !== ""
                        text: `Allumé depuis ${root.info.uptimeText}`
                    }

                    Chip {
                        visible: root.info.packageCount > 0
                        text: `${root.info.packageCount} paquets`
                    }
                }
            }

            TextButton {
                Layout.alignment: Qt.AlignTop
                // Titre lu par la recherche des Paramètres
                property string title: "Copier les informations"

                visible: root.info.loaded && !root.info.unavailable
                icon: "copy"
                text: "Copier"
                onClicked: SystemInfo.copy()
            }

            IconButton {
                Layout.alignment: Qt.AlignTop
                size: 30
                icon: root.info.loading ? "loader-circle" : "refresh-cw"
                enabled: !root.info.loading
                onClicked: SystemInfo.refresh()
            }
        }
    }

    // fastfetch absent ou illisible
    SettingsCard {
        visible: root.info.loaded && root.info.unavailable

        SettingRow {
            title: "Informations indisponibles (fastfetch introuvable)"
            description: "Installe fastfetch (pacman -S fastfetch) puis actualise"
        }
    }

    // ── Matériel ────────────────────────────────────────────────────────────
    SettingsCard {
        visible: !root.info.unavailable
        title: "Matériel"

        SettingRow {
            visible: root.info.cpu !== null
            title: "Processeur"

            Value {
                text: root.info.cpu?.name ?? ""
                sub: root.info.cpuSubtitle
            }
        }

        Repeater {
            model: root.info.gpus

            delegate: SettingRow {
                id: gpuRow

                required property var modelData

                title: "Carte graphique"

                Value {
                    text: gpuRow.modelData.name
                    sub: root.info.gpuSubtitle(gpuRow.modelData)
                }
            }
        }

        SettingRow {
            visible: root.info.memory !== null
            title: "Mémoire"
            description: root.info.swap ? `Swap : ${root.info.gib(root.info.swap.total)}` : ""

            Value {
                text: root.info.memory ? `${root.info.gib(root.info.memory.used)} sur ${root.info.gib(root.info.memory.total)}` : ""
                fill: root.info.memory ? root.info.memory.used / root.info.memory.total : 0
            }
        }

        Repeater {
            model: root.info.displays

            delegate: SettingRow {
                id: displayRow

                required property var modelData

                title: "Écran"
                description: modelData.model

                Value {
                    text: root.info.displayText(displayRow.modelData)
                }
            }
        }
    }

    // ── Stockage ────────────────────────────────────────────────────────────
    SettingsCard {
        visible: root.info.disks.length > 0
        title: "Stockage"

        Repeater {
            model: root.info.disks

            delegate: SettingRow {
                id: diskRow

                required property var modelData

                title: modelData.mount
                description: [modelData.label && modelData.mount !== "/" && !modelData.mount.endsWith(`/${modelData.label}`) ? modelData.label : "", modelData.fs].filter(x => x).join(" · ")

                Value {
                    text: root.info.diskText(diskRow.modelData)
                    fill: diskRow.modelData.used
                    alarm: diskRow.modelData.used > 0.9
                }
            }
        }
    }

    // ── Batterie (portable) ─────────────────────────────────────────────────
    SettingsCard {
        visible: root.portable && (root.info.battery !== null || Battery.limitSupported)
        title: "Batterie"

        SettingRow {
            visible: root.info.battery !== null
            title: "Santé"
            description: root.info.battery?.health < 80 ? "La batterie a perdu une bonne part de sa capacité d'origine" : "Capacité actuelle par rapport à la capacité d'origine"

            Value {
                text: `${root.info.battery?.health ?? 0} %`
                fill: (root.info.battery?.health ?? 0) / 100
            }
        }

        SettingRow {
            visible: (root.info.battery?.cycles ?? 0) > 0
            title: "Cycles de charge"

            Value {
                text: `${root.info.battery?.cycles ?? 0}`
            }
        }

        SettingRow {
            visible: Battery.limitSupported
            title: "Limite de charge"
            description: Battery.limitLabel

            TextButton {
                icon: "battery"
                text: "Régler"
                onClicked: Panels.showSettings("machine")
            }
        }
    }

    // ── Logiciels ───────────────────────────────────────────────────────────
    SettingsCard {
        visible: root.info.loaded
        title: "Logiciels"

        SettingRow {
            visible: root.info.hyprland !== ""
            title: "Hyprland"

            Value {
                text: root.info.hyprland
            }
        }

        SettingRow {
            visible: root.info.quickshell !== ""
            title: "Quickshell"

            Value {
                text: root.info.quickshell
            }
        }

        SettingRow {
            visible: root.info.riceCommit !== ""
            title: "Version du rice"
            description: {
                const d = root.info.riceDate ? new Date(`${root.info.riceDate}T12:00:00`) : null;
                return `frost · ${root.info.riceCommit}${d && !isNaN(d) ? ` du ${d.toLocaleDateString(Qt.locale("fr_FR"), "d MMMM yyyy")}` : ""}`;
            }

            TextButton {
                icon: "package"
                text: "Mises à jour"
                onClicked: Panels.show("updates", null)
            }
        }

        Repeater {
            model: root.info.packages

            delegate: SettingRow {
                id: pkgRow

                required property var modelData

                title: `Paquets ${modelData.label}`

                Value {
                    text: `${pkgRow.modelData.count}`
                }
            }
        }
    }
}
