import QtQuick
import qs.services
import qs.theme

// Tuile interne de l'îlot ; avec `target`, un clic ouvre cette vue détaillée.
Rectangle {
    id: root

    property string target: ""
    property real padding: 10
    default property alias content: holder.data

    radius: Theme.tileRadius
    color: area.pressed ? Theme.soft2 : area.containsMouse ? Theme.hover : Theme.soft
    border.width: 1
    border.color: Theme.line

    Behavior on color {
        ColorAnimation {
            duration: Theme.durFast
            easing.type: Theme.easing
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: root.target !== ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Island.go(root.target)
    }

    Item {
        id: holder

        anchors.fill: parent
        anchors.margins: root.padding
    }
}
