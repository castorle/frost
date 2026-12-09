import QtQuick
import QtQuick.Layouts
import qs.theme

MouseArea {
    id: root

    property string text
    property string icon: ""
    property bool primary: false
    property bool danger: false
    readonly property color ink: primary ? Theme.textOnAccent : danger ? Theme.danger : Theme.fg

    implicitWidth: row.implicitWidth + 24
    implicitHeight: 30
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    opacity: enabled ? 1 : 0.5

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.primary ? (root.containsMouse ? Qt.lighter(Theme.accent, 1.06) : Theme.accent) : root.pressed ? Theme.soft2 : root.containsMouse ? Theme.hover : Theme.soft

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - 24)
        spacing: 6

        Icon {
            visible: root.icon !== ""
            name: root.icon
            size: 14
            color: root.ink
        }

        StyledText {
            Layout.fillWidth: true
            text: root.text
            elide: Text.ElideRight
            color: root.ink
            font.pixelSize: Theme.fontSizeSmall + 1
            font.weight: Font.Bold
        }
    }
}
