pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.services
import qs.theme

// Notification : appli, heure, titre, corps, image, actions, bouton fermer.
// `popup` : carte de verre flottante (flou fourni par la fenêtre, contenu en fondu
// à l'apparition) ; sinon carte discrète dans le centre de contrôle.
MouseArea {
    id: root

    // Notification vivante, ou entrée d'historique d'une session précédente (archived)
    required property var notif
    property bool popup: false
    // Popup dans le blob de la barre : tuile posée sur la surface au lieu d'une carte de verre
    property bool tile: false
    readonly property bool archived: notif?.archived === true
    readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
    readonly property string appIcon: !notif ? "" : archived ? (notif.icon ?? "") : Notifs.iconOf(notif)
    readonly property string time: {
        if (!notif)
            return "";
        if (!archived)
            return Notifs.timeOf(notif);
        const d = new Date(notif.stamp);
        return d.toDateString() === new Date().toDateString() ? Qt.formatTime(d, "HH:mm") : Qt.formatDateTime(d, "dd/MM HH:mm");
    }
    property real appear: popup ? 0 : 1

    Component.onCompleted: appear = 1

    Behavior on appear {
        enabled: root.popup

        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    implicitHeight: content.implicitHeight + 24
    hoverEnabled: true
    cursorShape: archived ? Qt.ArrowCursor : Qt.PointingHandCursor
    onClicked: {
        if (!archived)
            Notifs.activate(notif);
    }

    GlassSurface {
        anchors.fill: parent
        visible: root.popup && !root.tile
        radius: Theme.tileRadius + 2
        color: root.containsMouse ? Qt.tint(Theme.panel, Theme.hover) : Theme.panel
        border.color: root.critical ? Theme.alpha(Theme.danger, 0.6) : Theme.line
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.popup || root.tile
        radius: Theme.tileRadius
        color: root.containsMouse ? Theme.hover : Theme.soft
        border.width: root.critical || root.tile ? 1 : 0
        border.color: root.critical ? Theme.alpha(Theme.danger, 0.6) : Theme.line

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    ColumnLayout {
        id: content

        anchors {
            fill: parent
            margins: 12
        }
        opacity: root.appear
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            IconImage {
                visible: root.appIcon !== ""
                implicitSize: 14
                source: root.appIcon
                asynchronous: true
            }

            StyledText {
                Layout.fillWidth: true
                text: root.notif?.appName || "Notification"
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            StyledText {
                text: root.time
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Normal
            }

            IconButton {
                size: 22
                iconSize: 14
                icon: "x"
                onClicked: root.archived ? Notifs.forgetArchived(root.notif) : Notifs.dismiss(root.notif)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    text: root.notif?.summary ?? ""
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    // Images du corps (émojis personnalisés…) : remplacées par leur texte
                    // alternatif, StyledText ne sait pas les charger
                    text: (root.notif?.body ?? "").replace(/<img\b[^>]*>/gi, tag => (/\balt\s*=\s*["']([^"']*)["']/i.exec(tag) ?? [])[1] ?? "")
                    textFormat: Text.StyledText
                    color: Theme.fg2
                    font.weight: Font.Normal
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    linkColor: Theme.accentText
                    // Seulement des liens web ou mail : pas de file://, ni de schéma d'appli
                    onLinkActivated: link => {
                        if (/^(https?|mailto):/i.test(link))
                            Qt.openUrlExternally(link);
                    }
                }
            }

            // Coins arrondis aussi sur l'image (un Image seul reste carré)
            ClippingRectangle {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignTop
                visible: image.source.toString() !== "" && image.status === Image.Ready
                radius: 10
                color: "transparent"

                Image {
                    id: image

                    anchors.fill: parent
                    // Images locales ou fournies par l'appli, jamais chargées depuis le réseau
                    source: root.archived || /^https?:/i.test(root.notif?.image ?? "") ? "" : root.notif?.image ?? ""
                    sourceSize: Qt.size(96, 96)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 4
            visible: actionsRepeater.count > 0
            spacing: 6

            Repeater {
                id: actionsRepeater

                model: root.archived ? [] : (root.notif?.actions ?? []).filter(a => a.identifier !== "default" && a.text !== "")

                delegate: TextButton {
                    required property NotificationAction modelData

                    text: modelData.text
                    implicitHeight: 26
                    onClicked: {
                        modelData.invoke();
                        if (!root.notif.resident)
                            Notifs.dismiss(root.notif);
                    }
                }
            }
        }
    }
}
