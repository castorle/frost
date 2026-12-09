import QtQuick
import qs.theme

MouseArea {
    id: root

    property bool checked: false

    signal toggled

    implicitWidth: 38
    implicitHeight: 22
    cursorShape: Qt.PointingHandCursor
    onClicked: toggled()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.accent : Theme.soft2

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }

        Rectangle {
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            width: 16
            height: 16
            radius: 8
            color: root.checked ? Theme.textOnAccent : Theme.fg2

            Behavior on x {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easing
                }
            }
        }
    }
}
