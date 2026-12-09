import QtQuick
import QtQuick.Layouts
import qs.theme

// Ligne de liste (réseaux, appareils, sorties audio). Les enfants s'ajoutent à droite.
MouseArea {
    id: root

    property string icon
    // Emoji (drapeau…) à la place de l'icône
    property string emoji: ""
    property string title
    property string subtitle
    property bool highlighted: false
    default property alias trailing: trail.data

    Layout.fillWidth: true
    implicitHeight: 48
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: root.highlighted ? Theme.accentSoft : root.containsMouse ? Theme.hover : "transparent"
        border.width: root.highlighted ? 1 : 0
        border.color: Theme.accentLine
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 12
            rightMargin: 8
        }
        spacing: 10

        Item {
            implicitWidth: 18
            implicitHeight: 18

            Icon {
                anchors.centerIn: parent
                visible: root.emoji === ""
                name: root.icon
                size: 18
                color: root.highlighted ? Theme.accentText : Theme.fg2
            }

            StyledText {
                anchors.centerIn: parent
                visible: root.emoji !== ""
                text: root.emoji
                font.pixelSize: 17
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.title
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.highlighted ? Theme.accentText : Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }

        RowLayout {
            id: trail

            spacing: 6
        }
    }
}
