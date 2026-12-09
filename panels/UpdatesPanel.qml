pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Mises à jour du système : liste des paquets (dépôts puis AUR), vérification, et
// mise à jour complète par paru dans kitty. Puis le rice : commits du dépôt frost à
// récupérer et bouton de mise à jour (tools/update-frost.sh).
Panel {
    id: root

    name: "updates"
    contentWidth: 360

    RowLayout {
        Layout.fillWidth: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                text: "Mises à jour"
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.ExtraBold
            }

            StyledText {
                text: Updates.checking ? "Vérification…" : Updates.count === 0 ? "Système à jour" : `${Updates.count} paquet${Updates.count > 1 ? "s" : ""}${Updates.aur.length > 0 ? ` dont ${Updates.aur.length} de l'AUR` : ""}`
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
            }
        }

        IconButton {
            icon: "refresh-cw"
            enabled: !Updates.checking
            opacity: enabled ? 1 : 0.5
            onClicked: {
                Updates.check();
                Updates.checkRice();
            }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 360)
        visible: Updates.count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 2
        model: Updates.all

        delegate: RowLayout {
            required property var modelData

            width: ListView.view.width
            spacing: 8

            StyledText {
                Layout.fillWidth: true
                text: modelData.name
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            // Pastille AUR
            Rectangle {
                visible: modelData.aur
                implicitWidth: aurLabel.implicitWidth + 10
                implicitHeight: 16
                radius: 8
                color: Theme.accentSoft

                StyledText {
                    id: aurLabel

                    anchors.centerIn: parent
                    text: "AUR"
                    color: Theme.accentText
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                }
            }

            StyledText {
                Layout.maximumWidth: 170
                text: `${modelData.from} → ${modelData.to}`
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall - 1
                elide: Text.ElideLeft
            }
        }
    }

    TextButton {
        Layout.fillWidth: true
        visible: Updates.count > 0
        primary: true
        icon: "package"
        text: "Mettre à jour (paru)"
        onClicked: Updates.startUpgrade()
    }

    SectionTitle {
        text: "Rice"

        StyledText {
            text: Updates.riceUpdating ? "Mise à jour…" : Updates.rice.length === 0 ? "À jour" : `${Updates.rice.length} commit${Updates.rice.length > 1 ? "s" : ""}`
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
        }
    }

    Repeater {
        model: Updates.rice.slice(0, 6)

        delegate: RowLayout {
            required property var modelData

            Layout.fillWidth: true
            spacing: 8

            StyledText {
                text: modelData.hash
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall - 1
            }

            StyledText {
                Layout.fillWidth: true
                text: modelData.subject
                elide: Text.ElideRight
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: Updates.rice.length > 6
        text: `… et ${Updates.rice.length - 6} de plus`
        color: Theme.muted
        font.pixelSize: Theme.fontSizeSmall
    }

    // Mise à jour bloquée : rien n'est touché, on explique pourquoi
    RowLayout {
        Layout.fillWidth: true
        visible: Updates.rice.length > 0 && Updates.riceBlocked !== ""
        spacing: 6

        Icon {
            name: "triangle-alert"
            size: 14
            color: Theme.danger
        }

        StyledText {
            Layout.fillWidth: true
            text: Updates.riceBlocked === "dirty" ? "Modifications locales non commitées : commite-les d'abord." : "Commits locaux pas encore poussés : synchronise le dépôt à la main."
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WordWrap
        }
    }

    TextButton {
        Layout.fillWidth: true
        visible: Updates.rice.length > 0
        enabled: Updates.riceBlocked === "" && !Updates.riceUpdating
        opacity: enabled ? 1 : 0.5
        primary: Updates.count === 0
        icon: "sparkles"
        text: Updates.riceUpdating ? "Mise à jour du rice…" : "Mettre à jour le rice"
        onClicked: Updates.updateRice()
    }
}
