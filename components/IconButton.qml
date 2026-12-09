import QtQuick
import qs.theme

MouseArea {
    id: root

    property string icon
    property color iconColor: Theme.fg2
    property real size: 28
    property real iconSize: Theme.iconSize
    property bool highlighted: false

    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Theme.barButtonRadius
        color: root.pressed ? Theme.soft2 : root.highlighted || root.containsMouse ? Theme.hover : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.iconColor
    }
}
