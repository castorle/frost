pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// Ligne de réglage à choix nombreux : titre et explication, puis pastilles sur
// plusieurs lignes. model = [{ id, label }].
ColumnLayout {
    id: root

    property string title
    property string description: ""
    property var model: []
    property var current

    signal selected(var id)

    Layout.fillWidth: true
    Layout.topMargin: 6
    Layout.bottomMargin: 8
    spacing: 8

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1

        StyledText {
            Layout.fillWidth: true
            text: root.title
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.description !== ""
            text: root.description
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: root.model

            delegate: TextButton {
                required property var modelData

                text: modelData.label
                primary: modelData.id === root.current
                implicitHeight: 28
                onClicked: root.selected(modelData.id)
            }
        }
    }
}
