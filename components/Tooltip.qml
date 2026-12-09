import QtQuick
import Quickshell
import qs.theme

// Infobulle sous un élément (barre, Paramètres) : affichée après un court survol.
// `hovered` : relié au survol de l'élément (containsMouse) par son propriétaire.
PopupWindow {
    id: root

    required property Item target
    property string text: ""
    property bool hovered: false
    property bool shown: false

    anchor.item: target
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    visible: shown && hovered && text !== ""
    implicitWidth: label.implicitWidth + 24
    implicitHeight: label.implicitHeight + 22
    color: "transparent"

    onHoveredChanged: {
        if (hovered)
            delay.restart();
        else {
            delay.stop();
            shown = false;
        }
    }

    Timer {
        id: delay

        interval: 450
        onTriggered: root.shown = true
    }

    Rectangle {
        anchors {
            fill: parent
            topMargin: 6
        }
        radius: 8
        color: Theme.card
        border.width: 1
        border.color: Theme.line

        StyledText {
            id: label

            anchors.centerIn: parent
            text: root.text
            color: Theme.fg2
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
        }
    }
}
