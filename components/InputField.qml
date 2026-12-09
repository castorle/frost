import QtQuick
import qs.theme

Rectangle {
    id: root

    property alias text: input.text
    property string placeholder
    property bool password: false

    signal accepted

    function focusInput(): void {
        input.forceActiveFocus();
    }

    implicitHeight: 36
    radius: 10
    color: Theme.soft
    border.width: 1
    border.color: input.activeFocus ? Theme.accentLine : Theme.line

    TextInput {
        id: input

        anchors {
            fill: parent
            leftMargin: 12
            rightMargin: 12
        }
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.fg
        selectionColor: Theme.accentSoft
        selectedTextColor: Theme.fg
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSize
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: root.accepted()
    }

    StyledText {
        anchors {
            fill: parent
            leftMargin: 12
        }
        visible: input.text === ""
        text: root.placeholder
        color: Theme.muted
        font.weight: Font.Normal
    }
}
